import XCTest
@testable import WachCore

/// Deterministischer Zufall für Tests.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

final class MathProblemTests: XCTestCase {
    func testEasyIsAdditionUpTo20() {
        var rng = SeededGenerator(state: 1)
        for _ in 0..<2000 {
            let p = MathProblem.make(.easy, using: &rng)
            XCTAssertEqual(p.operation, .add)
            XCTAssertLessThanOrEqual(p.answer, 20)
            XCTAssertGreaterThanOrEqual(p.lhs, 2)
            XCTAssertGreaterThanOrEqual(p.rhs, 2)
        }
    }

    func testMediumIsAddOrSubtractUpTo50WithPositiveResult() {
        var rng = SeededGenerator(state: 2)
        var ops = Set<MathProblem.Operation>()
        for _ in 0..<2000 {
            let p = MathProblem.make(.medium, using: &rng)
            ops.insert(p.operation)
            XCTAssertTrue([.add, .subtract].contains(p.operation))
            XCTAssertLessThanOrEqual(p.lhs, 50)
            XCTAssertLessThanOrEqual(p.answer, 50)
            XCTAssertGreaterThanOrEqual(p.answer, 2)
        }
        XCTAssertEqual(ops, [.add, .subtract])
    }

    func testHardIsMultiplicationUpTo12() {
        var rng = SeededGenerator(state: 3)
        for _ in 0..<2000 {
            let p = MathProblem.make(.hard, using: &rng)
            XCTAssertEqual(p.operation, .multiply)
            XCTAssertTrue((2...12).contains(p.lhs))
            XCTAssertTrue((2...12).contains(p.rhs))
            XCTAssertLessThanOrEqual(String(p.answer).count, MathProblem.maxAnswerDigits)
        }
    }

    func testAnswerCheckAndText() {
        let p = MathProblem(lhs: 34, rhs: 9, operation: .subtract)
        XCTAssertEqual(p.answer, 25)
        XCTAssertTrue(p.isCorrect("25"))
        XCTAssertFalse(p.isCorrect("24"))
        XCTAssertFalse(p.isCorrect(""))
        XCTAssertEqual(p.text, "34 − 9")
        XCTAssertEqual(p.spokenText, "34 minus 9")
    }

    func testDifficultySteps() {
        XCTAssertEqual(Difficulty.hard.easier, .medium)
        XCTAssertEqual(Difficulty.medium.easier, .easy)
        XCTAssertEqual(Difficulty.easy.easier, .easy)
    }
}

final class WakeFlowTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testMissionCountFollowsWakeLevel() {
        XCTAssertEqual(WakeFlow(wakeLevel: .gentle, ringStartedAt: start).missionCount, 1)
        XCTAssertEqual(WakeFlow(wakeLevel: .normal, ringStartedAt: start).missionCount, 2)
        XCTAssertEqual(WakeFlow(wakeLevel: .hard, ringStartedAt: start).missionCount, 3)
        XCTAssertEqual(WakeFlow(wakeLevel: .hard, ringStartedAt: start).difficulty, .hard)
    }

    func testEndsOnlyAfterAllMissionsSucceeded() {
        var flow = WakeFlow(wakeLevel: .hard, ringStartedAt: start)
        XCTAssertEqual(flow.handle(.answered(correct: true), at: start + 10), .nextMission)
        XCTAssertEqual(flow.phase, .mission(index: 1))
        XCTAssertEqual(flow.handle(.answered(correct: false), at: start + 15), .failed(simplified: false))
        XCTAssertEqual(flow.handle(.answered(correct: true), at: start + 20), .nextMission)
        XCTAssertFalse(flow.isFinished)
        XCTAssertEqual(flow.handle(.answered(correct: true), at: start + 30), .completed)
        XCTAssertEqual(flow.phase, .completed)
        XCTAssertEqual(flow.attempts, 4)
    }

    func testWrongAnswersNeverFinish() {
        var flow = WakeFlow(wakeLevel: .gentle, ringStartedAt: start)
        for i in 0..<50 {
            flow.handle(i.isMultiple(of: 2) ? .answered(correct: false) : .timedOut, at: start + Double(i))
        }
        XCTAssertFalse(flow.isFinished)
        XCTAssertNil(flow.result(alarmID: UUID(), occurrence: start))
    }

    func testThreeFailuresSimplifyAndEscalate() {
        var flow = WakeFlow(wakeLevel: .hard, ringStartedAt: start)
        XCTAssertEqual(flow.handle(.answered(correct: false), at: start + 1), .failed(simplified: false))
        XCTAssertEqual(flow.handle(.timedOut, at: start + 61), .failed(simplified: false))
        XCTAssertFalse(flow.isEscalated)
        XCTAssertEqual(flow.handle(.answered(correct: false), at: start + 70), .failed(simplified: true))
        XCTAssertTrue(flow.isEscalated)
        XCTAssertEqual(flow.difficulty, .medium)
        XCTAssertEqual(flow.failuresInMission, 0)
        XCTAssertEqual(flow.remainingTime(at: start + 70), 60)
        for t in 71...73 { flow.handle(.answered(correct: false), at: start + Double(t)) }
        XCTAssertEqual(flow.difficulty, .easy)
        for t in 74...76 { flow.handle(.answered(correct: false), at: start + Double(t)) }
        XCTAssertEqual(flow.difficulty, .easy)
    }

    func testTimerRestartsPerMissionAndOnTimeout() {
        var flow = WakeFlow(wakeLevel: .normal, ringStartedAt: start)
        XCTAssertEqual(flow.remainingTime(at: start + 20), 40)
        XCTAssertEqual(flow.remainingTime(at: start + 90), 0)
        flow.handle(.timedOut, at: start + 60)
        XCTAssertEqual(flow.remainingTime(at: start + 70), 50)
        flow.handle(.answered(correct: true), at: start + 80)
        XCTAssertEqual(flow.remainingTime(at: start + 80), 60)
    }

    func testEmergencyExitAlwaysPossibleAndRecordedAsFailure() {
        var flow = WakeFlow(wakeLevel: .hard, ringStartedAt: start)
        flow.handle(.answered(correct: false), at: start + 5)
        XCTAssertEqual(flow.handle(.emergencyExit, at: start + 30), .aborted)
        XCTAssertEqual(flow.phase, .aborted)
        XCTAssertEqual(flow.handle(.answered(correct: true), at: start + 31), .ignored)
        let id = UUID()
        let result = flow.result(alarmID: id, occurrence: start)
        XCTAssertEqual(result?.succeeded, false)
        XCTAssertEqual(result?.attempts, 1)
        XCTAssertEqual(result?.alarmID, id)
    }

    func testResultMeasuresFromOccurrence() {
        var flow = WakeFlow(wakeLevel: .gentle, ringStartedAt: start + 120)
        flow.handle(.answered(correct: true), at: start + 300)
        let result = flow.result(alarmID: UUID(), occurrence: start)
        XCTAssertEqual(result?.succeeded, true)
        XCTAssertEqual(result?.duration, 300)
        XCTAssertEqual(result?.date, start)
        XCTAssertEqual(result?.missionType, .math)
        XCTAssertNil(result?.verifiedAt)
    }
}

final class WakeResultLogTests: XCTestCase {
    var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return c
    }()

    func date(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func result(_ day: Int, minutes: Double, succeeded: Bool = true, alarm: UUID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!) -> WakeResult {
        WakeResult(alarmID: alarm, date: date(day, 6, 30), missionType: .math, attempts: 1,
                   duration: minutes * 60, succeeded: succeeded)
    }

    func testRecordReplacesSameOccurrenceAndSurvivesCoding() throws {
        var log = WakeResultLog()
        log.record(result(3, minutes: 9, succeeded: false), now: date(3, 7, 0))
        log.record(result(3, minutes: 6), now: date(3, 7, 0))
        log.record(result(2, minutes: 5), now: date(3, 7, 0))
        XCTAssertEqual(log.results.count, 2)
        XCTAssertEqual(log.results.map(\.succeeded), [true, true])
        XCTAssertEqual(log.results.first?.date, date(2, 6, 30))

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(WakeResultLog.self, from: encoder.encode(log))
        XCTAssertEqual(decoded, log)
    }

    func testOldResultsAreTrimmed() {
        var log = WakeResultLog()
        log.record(result(1, minutes: 5), now: date(1, 7, 0))
        log.record(result(3, minutes: 5), now: date(1, 7, 0).addingTimeInterval(WakeResultLog.retention + 86_400))
        XCTAssertEqual(log.results.count, 1)
    }

    func testComparisonWithYesterday() {
        var log = WakeResultLog()
        log.record(result(2, minutes: 9), now: date(4, 7, 0))
        let today = result(3, minutes: 5)
        log.record(today, now: date(4, 7, 0))
        XCTAssertEqual(log.comparison(for: today, calendar: calendar), .faster(minutes: 4, yesterday: true))
    }

    func testComparisonSkipsFailuresAndSameDay() {
        var log = WakeResultLog()
        log.record(result(1, minutes: 3), now: date(4, 7, 0))
        log.record(result(2, minutes: 1, succeeded: false), now: date(4, 7, 0))
        let today = result(3, minutes: 8)
        log.record(today, now: date(4, 7, 0))
        XCTAssertEqual(log.comparison(for: today, calendar: calendar), .slower(minutes: 5, yesterday: false))
        XCTAssertNil(log.comparison(for: result(1, minutes: 3), calendar: calendar))
    }
}

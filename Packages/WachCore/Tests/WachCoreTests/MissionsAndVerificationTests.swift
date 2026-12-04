import XCTest
@testable import WachCore

final class MissionEngineTests: XCTestCase {
    func missions(_ priorities: [MissionType: Int], disabled: Set<MissionType> = []) -> [Mission] {
        MissionCatalog.defaults.map { m in
            var m = m
            m.priority = priorities[m.type] ?? MissionEngine.startPriority
            m.isEnabled = !disabled.contains(m.type)
            return m
        }
    }

    func testNeverPicksDisabledOrDisallowed() {
        var rng = SeededGenerator(state: 7)
        let all = missions([:], disabled: [.shake])
        for _ in 0..<500 {
            let picked = MissionEngine.select(count: 3, from: all, allowed: [.math, .shake, .memory, .photo],
                                              recent: [], using: &rng)
            XCTAssertEqual(picked.count, 3)
            XCTAssertFalse(picked.contains(.shake))
            XCTAssertTrue(Set(picked).isSubset(of: [.math, .memory, .photo]))
            XCTAssertEqual(Set(picked).count, 3, "Ohne Wiederholung, solange genug Missionen da sind")
        }
    }

    func testFallsBackToMathWhenNothingAllowed() {
        var rng = SeededGenerator(state: 1)
        XCTAssertEqual(MissionEngine.select(count: 2, from: missions([:]), allowed: [], recent: [], using: &rng),
                       [.math, .math])
    }

    func testRepeatsWhenMoreSlotsThanMissions() {
        var rng = SeededGenerator(state: 3)
        let picked = MissionEngine.select(count: 3, from: missions([:]), allowed: [.math], recent: [], using: &rng)
        XCTAssertEqual(picked, [.math, .math, .math])
    }

    func testHigherPriorityIsChosenMoreOften() {
        var rng = SeededGenerator(state: 11)
        let all = missions([.math: 95, .memory: 10])
        var counts: [MissionType: Int] = [:]
        for _ in 0..<3000 {
            let first = MissionEngine.select(count: 1, from: all, allowed: [.math, .memory], recent: [], using: &rng)[0]
            counts[first, default: 0] += 1
        }
        XCTAssertGreaterThan(counts[.math, default: 0], counts[.memory, default: 0] * 5)
    }

    func testRecentMissionsAreShownLessOften() {
        var rng = SeededGenerator(state: 5)
        let all = missions([:])
        var mathFirst = 0
        for _ in 0..<3000 {
            if MissionEngine.select(count: 1, from: all, allowed: [.math, .memory], recent: [.math], using: &rng)[0] == .math {
                mathFirst += 1
            }
        }
        XCTAssertLessThan(mathFirst, 1000)
    }

    func testLearningRules() {
        var m = MissionCatalog.defaultMission(.math)
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        MissionEngine.learn(&m, attempts: 1, succeeded: true, at: date)
        XCTAssertEqual(m.priority, 45)
        XCTAssertEqual(m.lastUsedAt, date)
        MissionEngine.learn(&m, attempts: 3, succeeded: true, at: date)
        XCTAssertEqual(m.priority, 55)
        MissionEngine.learn(&m, attempts: 2, succeeded: true, at: date)
        XCTAssertEqual(m.priority, 55)
        MissionEngine.apply(.tooEasy, to: &m)
        XCTAssertEqual(m.priority, 70)
        MissionEngine.apply(.tooHard, to: &m)
        MissionEngine.apply(.tooHard, to: &m)
        XCTAssertEqual(m.priority, 40)
        for _ in 0..<20 { MissionEngine.apply(.tooEasy, to: &m) }
        XCTAssertEqual(m.priority, 100)
    }

    func testAtLeastThreeStayActive() {
        let three = missions([:], disabled: [.photo, .steps, .toothbrush, .light, .code])
        XCTAssertFalse(MissionEngine.canDisable(.math, in: three))
        XCTAssertTrue(MissionEngine.canDisable(.photo, in: three), "Bereits aus")
        XCTAssertTrue(MissionEngine.canDisable(.math, in: missions([:])))
    }

    func testCatalogMergeKeepsSettings() {
        var stored = [MissionCatalog.defaultMission(.math)]
        stored[0].isEnabled = false
        let merged = MissionCatalog.merged(stored)
        XCTAssertEqual(merged.count, 8)
        XCTAssertEqual(merged.first?.isEnabled, false)
    }
}

final class VerificationFlowTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testCannotBeSkippedDuringWait() {
        var flow = VerificationFlow(start: start)
        XCTAssertEqual(flow.confirm(now: start + 60), .none)
        XCTAssertEqual(flow.tick(now: start + 299), .none)
        XCTAssertEqual(flow.remaining(at: start + 200), 100)
        XCTAssertEqual(flow.safetyAlarmDate, start + 360)
    }

    func testConfirmInWindowVerifies() {
        var flow = VerificationFlow(start: start)
        XCTAssertEqual(flow.tick(now: start + 300), .showConfirm)
        XCTAssertEqual(flow.confirm(now: start + 320), .verified)
        XCTAssertTrue(flow.isVerified)
        XCTAssertNil(flow.safetyAlarmDate)
    }

    func testMissedConfirmRingsQuietThenLoud() {
        var flow = VerificationFlow(start: start)
        flow.tick(now: start + 300)
        XCTAssertEqual(flow.tick(now: start + 360), .ring)
        XCTAssertEqual(flow.phase, .ringing)
        XCTAssertEqual(flow.ringVolume, 0.4)
        XCTAssertEqual(flow.confirm(now: start + 400), .restarted)
        XCTAssertEqual(flow.round, 2)
        XCTAssertEqual(flow.safetyAlarmDate, start + 400 + 360)
        flow.tick(now: start + 700)
        XCTAssertEqual(flow.tick(now: start + 760), .ring)
        XCTAssertEqual(flow.failures, 2)
        XCTAssertEqual(flow.ringVolume, 1)
    }

    func testLongAbsenceCountsAsMissed() {
        var flow = VerificationFlow(start: start)
        XCTAssertEqual(flow.tick(now: start + 900), .ring)
        XCTAssertEqual(flow.failures, 1)
    }

    func testRestoredRingingState() {
        var flow = VerificationFlow.ringing(failures: 1, round: 1)
        XCTAssertEqual(flow.phase, .ringing)
        XCTAssertEqual(flow.confirm(now: start), .restarted)
        XCTAssertEqual(flow.round, 2)
    }

    func testVerifyIdentifierRoundTrip() {
        let fire = PlannedFire(alarmID: UUID(), occurrence: start, kind: .verify, index: 2, fireDate: start + 360)
        let parsed = PlannedFire.parse(fire.identifier)
        XCTAssertEqual(parsed?.kind, .verify)
        XCTAssertEqual(parsed?.index, 2)
        XCTAssertTrue(FireKind.verify.rings)
    }
}

final class MissionLogicTests: XCTestCase {
    func testShakeCountsDistinctMovements() {
        var counter = ShakeCounter()
        var t = 0.0
        for _ in 0..<40 {
            counter.add(x: 2, y: 0, z: 0, at: t); t += 0.05
            counter.add(x: 2.2, y: 0, z: 0, at: t); t += 0.05   // gleiche Bewegung, zählt nicht
            counter.add(x: 0.1, y: 0, z: 0, at: t); t += 0.15  // Ruhe
        }
        XCTAssertEqual(counter.count, ShakeCounter.target)
        XCTAssertTrue(counter.isDone)
    }

    func testShakeIgnoresSmallMovements() {
        var counter = ShakeCounter()
        for i in 0..<100 { counter.add(x: 0.6, y: 0.3, z: 0.2, at: Double(i) * 0.3) }
        XCTAssertEqual(counter.count, 0)
    }

    func testMemoryGame() {
        var rng = SeededGenerator(state: 9)
        var game = MemoryGame(pairs: 3, using: &rng)
        XCTAssertEqual(game.cards.count, 6)
        XCTAssertEqual(Set(game.cards.map(\.symbol)).count, 3)
        let first = game.cards[0]
        let wrong = game.cards.first { $0.symbol != first.symbol }!
        XCTAssertEqual(game.flip(first.id), .first)
        XCTAssertEqual(game.flip(first.id), .ignored)
        XCTAssertEqual(game.flip(wrong.id), .mismatch)
        game.hideMismatch()
        XCTAssertTrue(game.cards.allSatisfy { !$0.isFaceUp })
        // Alle Paare lösen.
        for symbol in Set(game.cards.map(\.symbol)) {
            let pair = game.cards.filter { $0.symbol == symbol }
            game.flip(pair[0].id)
            XCTAssertEqual(game.flip(pair[1].id), .match)
        }
        XCTAssertTrue(game.isDone)
        XCTAssertEqual(MemoryGame(pairs: 2, using: &rng).cards.count, 4)
    }

    func testMismatchIsHiddenOnNextFlip() {
        var rng = SeededGenerator(state: 4)
        var game = MemoryGame(pairs: 3, using: &rng)
        let a = game.cards[0]
        let b = game.cards.first { $0.symbol != a.symbol }!
        let c = game.cards.first { $0.id != a.id && $0.id != b.id }!
        game.flip(a.id); game.flip(b.id)
        XCTAssertEqual(game.flip(c.id), .first)
        XCTAssertEqual(game.cards.filter(\.isFaceUp).map(\.id), [c.id])
    }

    func pixels(_ rgb: (UInt8, UInt8, UInt8), count: Int) -> [UInt8] {
        (0..<count).flatMap { _ in [rgb.0, rgb.1, rgb.2, 255] }
    }

    func testPhotoAnalysis() {
        let green = PhotoAnalysis.analyze(pixels: pixels((40, 160, 50), count: 50) + pixels((90, 90, 90), count: 50), bytesPerPixel: 4)
        XCTAssertEqual(green.greenFraction, 0.5, accuracy: 0.001)
        XCTAssertEqual(PhotoTask.somethingGreen.evaluate(green), .passed)

        let gray = PhotoAnalysis.analyze(pixels: pixels((120, 120, 120), count: 100), bytesPerPixel: 4)
        XCTAssertEqual(PhotoTask.somethingGreen.evaluate(gray), .failed)
        XCTAssertEqual(gray.contrast, 0, accuracy: 0.001)

        let dark = PhotoAnalysis.analyze(pixels: pixels((5, 5, 5), count: 100), bytesPerPixel: 4)
        XCTAssertEqual(PhotoTask.light.evaluate(dark), .failed)
        XCTAssertEqual(PhotoTask.toothbrush.evaluate(dark), .failed)

        let lamp = PhotoAnalysis.analyze(pixels: pixels((255, 255, 250), count: 20) + pixels((60, 60, 60), count: 80), bytesPerPixel: 4)
        XCTAssertEqual(PhotoTask.light.evaluate(lamp), .passed)

        let room = PhotoAnalysis.analyze(pixels: pixels((200, 180, 160), count: 50) + pixels((40, 50, 60), count: 50), bytesPerPixel: 4)
        XCTAssertEqual(PhotoTask.toothbrush.evaluate(room), .askUser)
        XCTAssertEqual(PhotoTask.toothbrush.evaluate(room, labels: ["toothbrush": 0.7]), .passed)
    }

    func testActivityMeterCountsOnlyMovement() {
        var meter = ActivityMeter()
        var t = 0.0
        for _ in 0..<100 { meter.add(magnitude: 0.05, at: t); t += 0.1 }  // 10 s Ruhe
        XCTAssertEqual(meter.activeSeconds, 0)
        for _ in 0..<310 { meter.add(magnitude: 0.6, at: t); t += 0.1 }   // 31 s Bewegung
        XCTAssertTrue(meter.isDone)
        var paused = ActivityMeter()
        paused.add(magnitude: 1, at: 0)
        paused.add(magnitude: 1, at: 60) // Lücke zählt höchstens 0,5 s
        XCTAssertEqual(paused.activeSeconds, 0.5)
    }

    func testWakeCode() {
        XCTAssertTrue(WakeCode.isValid("0427"))
        XCTAssertFalse(WakeCode.isValid("427"))
        XCTAssertFalse(WakeCode.isValid("12a4"))
    }
}

final class StatsAndAccessTests: XCTestCase {
    var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return c
    }()

    func day(_ d: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: 6, minute: 30))!
    }

    func result(_ d: Int, ok: Bool = true, verified: Bool = false, mission: MissionType = .math,
                attempts: Int = 1, minutes: Double = 4) -> WakeResult {
        WakeResult(alarmID: UUID(), date: day(d), missionType: mission, attempts: attempts,
                   duration: minutes * 60, succeeded: ok, verifiedAt: verified ? day(d) + 600 : nil)
    }

    func testStats() {
        let results = [result(20, ok: false), result(21, verified: true, mission: .shake, attempts: 1, minutes: 2),
                       result(22, mission: .math, attempts: 3), result(23, verified: true, mission: .shake, minutes: 4),
                       result(24, verified: true, mission: .math, attempts: 2, minutes: 6)]
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 9))!
        let stats = WakeStats.compute(results, now: now, calendar: calendar)
        XCTAssertEqual(stats.last7.succeeded, 4)
        XCTAssertEqual(stats.last7.total, 5)
        XCTAssertEqual(stats.streak, 4)
        XCTAssertEqual(stats.verifiedRate!, 0.6, accuracy: 0.001)
        XCTAssertEqual(stats.bestMission, .shake)
        XCTAssertEqual(stats.averageDuration!, 4 * 60, accuracy: 0.001)
    }

    func testStreakSurvivesTodayWithoutResultButBreaksOnGap() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 5))!
        let stats = WakeStats.compute([result(21), result(23)], now: now, calendar: calendar)
        XCTAssertEqual(stats.streak, 1)
        XCTAssertEqual(WakeStats.compute([], now: now, calendar: calendar).last7.rate, nil)
    }

    func testCSV() {
        var log = WakeResultLog()
        log.record(result(3, verified: true), now: day(3))
        let lines = log.csv().split(separator: "\n")
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[0], "date,alarm_id,mission,attempts,duration_seconds,succeeded,verified_at")
        XCTAssertTrue(lines[1].hasSuffix(",math,1,240,1,2026-12-03T05:40:00Z"))
    }

    func testMarkVerified() {
        var log = WakeResultLog()
        let r = result(3)
        log.record(r, now: day(3))
        log.markVerified(alarmID: r.alarmID, occurrence: r.date, at: day(3) + 400)
        XCTAssertEqual(log.results.count, 1)
        XCTAssertEqual(log.results[0].verifiedAt, day(3) + 400)
        XCTAssertTrue(log.hasResult(alarmID: r.alarmID, occurrence: r.date))
    }

    func testAccessPolicy() {
        let install = day(1)
        var policy = AccessPolicy(isPremium: false, successfulWakes: 5, installDate: install, now: install + 3600)
        XCTAssertTrue(policy.hasFullAccess, "Vor 72 Stunden ist alles frei")
        XCTAssertFalse(policy.shouldShowPaywall(alreadyShown: false))
        policy.now = install + AccessPolicy.paywallDelay
        policy.successfulWakes = 2
        XCTAssertTrue(policy.hasFullAccess, "Vor drei erfolgreichen Wecken ist alles frei")
        policy.successfulWakes = 3
        XCTAssertFalse(policy.hasFullAccess)
        XCTAssertTrue(policy.shouldShowPaywall(alreadyShown: false))
        XCTAssertFalse(policy.shouldShowPaywall(alreadyShown: true))
        XCTAssertEqual(policy.maxEnabledAlarms, 1)
        XCTAssertEqual(policy.allowedMissions, [.math, .shake, .memory])
        XCTAssertFalse(policy.verificationAvailable)
        policy.isPremium = true
        XCTAssertTrue(policy.hasFullAccess)
        XCTAssertNil(policy.maxEnabledAlarms)
        XCTAssertFalse(policy.shouldShowPaywall(alreadyShown: false))
    }
}

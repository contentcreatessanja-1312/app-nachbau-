import XCTest
@testable import WachCore

final class ReconcilerTests: XCTestCase {
    func fire(_ kind: FireKind, minute: Int) -> PlannedFire {
        let occ = Date(timeIntervalSince1970: 1_800_000_000)
        return PlannedFire(alarmID: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!,
                           occurrence: occ, kind: kind, fireDate: occ.addingTimeInterval(TimeInterval(minute * 60)))
    }

    func testEverythingMissingIsScheduled() {
        let plan = [fire(.main, minute: 0), fire(.backup, minute: 5)]
        let result = AlarmReconciler.reconcile(plan: plan, pending: [], previouslyScheduled: [])
        XCTAssertEqual(result.toSchedule, plan)
        XCTAssertTrue(result.toRemove.isEmpty)
        XCTAssertTrue(result.vanished.isEmpty)
    }

    func testInSyncDoesNothing() {
        let plan = [fire(.main, minute: 0), fire(.backup, minute: 5)]
        let ids = Set(plan.map(\.identifier))
        let result = AlarmReconciler.reconcile(plan: plan, pending: ids, previouslyScheduled: ids)
        XCTAssertTrue(result.isInSync)
    }

    func testVanishedAlarmIsRescheduledAndReported() {
        let main = fire(.main, minute: 0)
        let backup = fire(.backup, minute: 5)
        let ids: Set = [main.identifier, backup.identifier]
        let result = AlarmReconciler.reconcile(plan: [main, backup], pending: [backup.identifier], previouslyScheduled: ids)
        XCTAssertEqual(result.toSchedule, [main])
        XCTAssertEqual(result.vanished, [main])
    }

    func testStaleOwnRequestsAreRemovedForeignOnesKept() {
        let main = fire(.main, minute: 0)
        let pending: Set = [main.identifier, "wach.old-thing", "fremde-app-id"]
        let result = AlarmReconciler.reconcile(plan: [main], pending: pending, previouslyScheduled: [])
        XCTAssertEqual(result.toRemove, ["wach.old-thing"])
        XCTAssertTrue(result.toSchedule.isEmpty)
    }
}

final class ValidationTests: XCTestCase {
    let planner: AlarmPlanner = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return AlarmPlanner(calendar: cal)
    }()

    func testValidAlarm() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let alarm = Alarm(time: now.addingTimeInterval(8 * 3600))
        let v = AlarmValidation.validate(alarm, now: now, planner: planner)
        XCTAssertTrue(v.isValid)
        XCTAssertTrue(v.hints.isEmpty)
    }

    func testAlarmWithoutMissionOrSoundIsInvalid() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let alarm = Alarm(time: now.addingTimeInterval(8 * 3600), soundName: " ", missionIDs: [])
        let v = AlarmValidation.validate(alarm, now: now, planner: planner)
        XCTAssertEqual(v.issues, [.missingMission, .missingSound])
    }

    func testOneOffInPastIsInvalid() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let alarm = Alarm(time: now.addingTimeInterval(-60))
        XCTAssertEqual(AlarmValidation.validate(alarm, now: now, planner: planner).issues, [.oneOffInPast])
    }

    func testLabelTooLong() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let alarm = Alarm(time: now.addingTimeInterval(8 * 3600), label: String(repeating: "x", count: 41))
        XCTAssertEqual(AlarmValidation.validate(alarm, now: now, planner: planner).issues, [.labelTooLong])
    }

    func testShortSleepIsHintNotError() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let alarm = Alarm(time: now.addingTimeInterval(3 * 3600))
        let v = AlarmValidation.validate(alarm, now: now, planner: planner)
        XCTAssertTrue(v.isValid)
        let expected: TimeInterval = 3 * 3600
        XCTAssertEqual(v.hints, [AlarmHint.shortSleep(expected)])
        XCTAssertEqual(v.shortSleep, expected)
    }

    func testRepeatPresetDetection() {
        XCTAssertEqual(RepeatPreset(weekdays: []), .once)
        XCTAssertEqual(RepeatPreset(weekdays: Set(1...7)), .daily)
        XCTAssertEqual(RepeatPreset(weekdays: [2, 3, 4, 5, 6]), .weekdays)
        XCTAssertEqual(RepeatPreset(weekdays: [1, 7]), .weekend)
        XCTAssertEqual(RepeatPreset(weekdays: [2, 4]), .custom)
    }

    func testDurationText() {
        XCTAssertEqual(DurationText.hoursMinutes(7 * 3600 + 42 * 60), "7 Std. 42 Min.")
        XCTAssertEqual(DurationText.hoursMinutes(7 * 3600 + 41 * 60 + 1), "7 Std. 42 Min.")
        XCTAssertEqual(DurationText.hoursMinutes(8 * 3600), "8 Std.")
        XCTAssertEqual(DurationText.hoursMinutes(42 * 60), "42 Min.")
        XCTAssertEqual(DurationText.hoursMinutes(5), "1 Min.")
    }

    func testDeterministicUUIDIsStableAndDistinct() {
        XCTAssertEqual(DeterministicUUID.make(from: "a"), DeterministicUUID.make(from: "a"))
        XCTAssertNotEqual(DeterministicUUID.make(from: "a"), DeterministicUUID.make(from: "b"))
        XCTAssertEqual(MissionType.math.builtInID, MissionType.math.builtInID)
        XCTAssertNotEqual(MissionType.math.builtInID, MissionType.shake.builtInID)
    }
}

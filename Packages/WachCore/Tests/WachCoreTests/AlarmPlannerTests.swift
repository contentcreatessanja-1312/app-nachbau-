import XCTest
@testable import WachCore

final class AlarmPlannerTests: XCTestCase {
    var calendar: Calendar!
    var planner: AlarmPlanner!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
        cal.locale = Locale(identifier: "de_DE")
        calendar = cal
        planner = AlarmPlanner(calendar: cal)
    }

    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int, _ s: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: s))!
    }

    func repeating(_ h: Int, _ m: Int, _ weekdays: Set<Int>, backup: Bool = true) -> Alarm {
        Alarm(id: UUID(uuidString: "11111111-2222-3333-4444-555555555555")!,
              time: date(2026, 1, 1, h, m), weekdays: weekdays, backupEnabled: backup)
    }

    // MARK: Weckzeitpunkte

    func testOneOffAlarmInFutureFiresOnce() {
        let now = date(2026, 12, 3, 22, 0)
        let alarm = Alarm(time: date(2026, 12, 4, 6, 30))
        let occ = planner.occurrences(of: alarm, after: now, through: now.addingTimeInterval(86_400))
        XCTAssertEqual(occ, [date(2026, 12, 4, 6, 30)])
    }

    func testOneOffAlarmInPastDoesNotFire() {
        let now = date(2026, 12, 4, 7, 0)
        let alarm = Alarm(time: date(2026, 12, 4, 6, 30))
        XCTAssertNil(planner.nextOccurrence(of: alarm, after: now))
    }

    func testDisabledAlarmHasNoOccurrences() {
        var alarm = repeating(6, 30, RepeatPreset.allDays)
        alarm.isEnabled = false
        let now = date(2026, 12, 3, 22, 0)
        XCTAssertTrue(planner.occurrences(of: alarm, after: now, through: now.addingTimeInterval(7 * 86_400)).isEmpty)
    }

    func testWeekdayAlarmSkipsWeekend() {
        // 3.12.2026 ist ein Donnerstag.
        let now = date(2026, 12, 3, 22, 0)
        let alarm = repeating(6, 30, RepeatPreset.workdays)
        let occ = planner.occurrences(of: alarm, after: now, through: date(2026, 12, 9, 23, 59))
        XCTAssertEqual(occ, [
            date(2026, 12, 4, 6, 30), // Fr
            date(2026, 12, 7, 6, 30), // Mo
            date(2026, 12, 8, 6, 30), // Di
            date(2026, 12, 9, 6, 30)  // Mi
        ])
    }

    func testAlarmLaterTodayIsNextOccurrence() {
        let now = date(2026, 12, 3, 5, 0)
        let alarm = repeating(6, 30, RepeatPreset.allDays)
        XCTAssertEqual(planner.nextOccurrence(of: alarm, after: now), date(2026, 12, 3, 6, 30))
    }

    func testAlarmExactlyNowIsNotPlannedAgain() {
        let now = date(2026, 12, 3, 6, 30)
        let alarm = repeating(6, 30, RepeatPreset.allDays)
        XCTAssertEqual(planner.nextOccurrence(of: alarm, after: now), date(2026, 12, 4, 6, 30))
    }

    func testNextOccurrenceSkipsDoneOccurrences() {
        let now = date(2026, 12, 3, 5, 0)
        let alarm = repeating(6, 30, RepeatPreset.allDays)
        let done: Set = [OccurrenceKey(alarmID: alarm.id, occurrence: date(2026, 12, 3, 6, 30))]
        XCTAssertEqual(planner.nextOccurrence(of: alarm, after: now, excluding: done), date(2026, 12, 4, 6, 30))
    }

    func testNextRingPicksEarliestAlarm() {
        let now = date(2026, 12, 3, 22, 0)
        let late = Alarm(time: date(2026, 1, 1, 7, 0), weekdays: RepeatPreset.allDays)
        let early = Alarm(time: date(2026, 1, 1, 6, 0), weekdays: RepeatPreset.allDays)
        let next = planner.nextRing(in: [late, early], after: now)
        XCTAssertEqual(next?.alarm.id, early.id)
        XCTAssertEqual(next?.date, date(2026, 12, 4, 6, 0))
    }

    // MARK: Zeitumstellung

    func testSpringForwardNonexistentTimeStillRingsOnce() {
        // 29.3.2026: 02:00 → 03:00 in Berlin. 02:30 existiert nicht.
        let now = date(2026, 3, 28, 22, 0)
        let alarm = repeating(2, 30, RepeatPreset.allDays)
        let occ = planner.occurrences(of: alarm, after: now, through: date(2026, 3, 29, 23, 0))
        XCTAssertEqual(occ.count, 1)
        XCTAssertTrue(calendar.isDate(occ[0], inSameDayAs: date(2026, 3, 29, 12, 0)))
        XCTAssertGreaterThanOrEqual(occ[0], date(2026, 3, 29, 3, 0))
    }

    func testFallBackRepeatedTimeRingsOnlyOnce() {
        // 25.10.2026: 03:00 → 02:00 in Berlin. 02:30 gibt es zweimal.
        let now = date(2026, 10, 24, 22, 0)
        let alarm = repeating(2, 30, RepeatPreset.allDays)
        let occ = planner.occurrences(of: alarm, after: now, through: date(2026, 10, 25, 23, 0))
        XCTAssertEqual(occ.count, 1)
    }

    func testOccurrencesKeepLocalTimeAcrossDSTChange() {
        let now = date(2026, 10, 23, 12, 0)
        let alarm = repeating(6, 30, RepeatPreset.allDays)
        let occ = planner.occurrences(of: alarm, after: now, through: date(2026, 10, 27, 12, 0))
        XCTAssertEqual(occ.count, 4)
        for o in occ {
            let c = calendar.dateComponents([.hour, .minute], from: o)
            XCTAssertEqual(c.hour, 6)
            XCTAssertEqual(c.minute, 30)
        }
    }

    // MARK: Plan

    func testPlanContainsNoticeMainAndBackup() {
        let now = date(2026, 12, 3, 22, 0)
        let alarm = Alarm(time: date(2026, 12, 4, 6, 30))
        let plan = planner.plan([alarm], now: now)
        XCTAssertEqual(plan.fires.map(\.kind), [.notice, .main, .backup])
        XCTAssertEqual(plan.fires.map(\.fireDate), [
            date(2026, 12, 4, 6, 28),
            date(2026, 12, 4, 6, 30),
            date(2026, 12, 4, 6, 35)
        ])
        XCTAssertFalse(plan.isTruncated)
        XCTAssertEqual(plan.coverageEnd, date(2026, 12, 4, 6, 30))
    }

    func testBackupIsFiveMinutesAfterMainAcrossMidnight() {
        let now = date(2026, 12, 3, 22, 0)
        let alarm = Alarm(time: date(2026, 12, 3, 23, 58))
        let backup = planner.plan([alarm], now: now).fires.first { $0.kind == .backup }
        XCTAssertEqual(backup?.fireDate, date(2026, 12, 4, 0, 3))
    }

    func testBackupDisabledIsNotPlanned() {
        let now = date(2026, 12, 3, 22, 0)
        var alarm = Alarm(time: date(2026, 12, 4, 6, 30))
        alarm.backupEnabled = false
        XCTAssertFalse(planner.plan([alarm], now: now).fires.contains { $0.kind == .backup })
    }

    func testBackupStillPlannedShortlyAfterMainAlarm() {
        // App wird 2 Minuten nach dem Alarm geöffnet: das Backup muss noch geplant bleiben.
        let now = date(2026, 12, 4, 6, 32)
        let alarm = Alarm(time: date(2026, 12, 4, 6, 30))
        let plan = planner.plan([alarm], now: now)
        XCTAssertEqual(plan.fires.map(\.kind), [.backup])
        XCTAssertEqual(plan.fires.first?.fireDate, date(2026, 12, 4, 6, 35))
    }

    func testDoneOccurrenceHasNoBackup() {
        let now = date(2026, 12, 4, 6, 32)
        let alarm = Alarm(time: date(2026, 12, 4, 6, 30))
        let done: Set = [OccurrenceKey(alarmID: alarm.id, occurrence: alarm.time)]
        XCTAssertTrue(planner.plan([alarm], now: now, excluding: done).fires.isEmpty)
    }

    func testEchoesAreBetweenMainAndBackup() {
        planner.echoCount = 4
        let now = date(2026, 12, 3, 22, 0)
        let alarm = Alarm(time: date(2026, 12, 4, 6, 30))
        let plan = planner.plan([alarm], now: now)
        XCTAssertEqual(plan.fires.map(\.kind), [.notice, .main, .echo, .echo, .echo, .echo, .backup])
        XCTAssertEqual(plan.fires.filter { $0.kind == .echo }.map(\.index), [1, 2, 3, 4])
        XCTAssertEqual(plan.fires.last?.fireDate, date(2026, 12, 4, 6, 35))
    }

    func testEchoesNeverCollideWithBackup() {
        planner.echoCount = 10
        let now = date(2026, 12, 3, 22, 0)
        let alarm = Alarm(time: date(2026, 12, 4, 6, 30))
        let echoes = planner.plan([alarm], now: now).fires.filter { $0.kind == .echo }
        XCTAssertEqual(echoes.count, 4)
    }

    func testNoticeCanBeDisabled() {
        planner.includeNotice = false
        let now = date(2026, 12, 3, 22, 0)
        let alarm = Alarm(time: date(2026, 12, 4, 6, 30))
        XCTAssertEqual(planner.plan([alarm], now: now).fires.map(\.kind), [.main, .backup])
    }

    func testPlanRespectsSystemLimitWithWholeOccurrences() {
        planner.maxFires = 10
        let now = date(2026, 12, 3, 22, 0)
        let alarm = repeating(6, 30, RepeatPreset.allDays)
        let plan = planner.plan([alarm], now: now)
        // 3 Termine pro Morgen → höchstens 3 ganze Morgen.
        XCTAssertEqual(plan.fires.count, 9)
        XCTAssertTrue(plan.isTruncated)
        XCTAssertEqual(plan.coverageEnd, date(2026, 12, 6, 6, 30))
        // Jeder geplante Morgen hat sein Backup.
        let mains = plan.fires.filter { $0.kind == .main }.map(\.occurrence)
        let backups = plan.fires.filter { $0.kind == .backup }.map(\.occurrence)
        XCTAssertEqual(mains, backups)
    }

    func testPlanIsSortedAndHasUniqueIdentifiers() {
        let now = date(2026, 12, 3, 22, 0)
        let a = Alarm(time: date(2026, 1, 1, 6, 30), weekdays: RepeatPreset.allDays)
        let b = Alarm(time: date(2026, 1, 1, 6, 31), weekdays: RepeatPreset.workdays)
        let plan = planner.plan([a, b], now: now)
        XCTAssertEqual(plan.fires.map(\.fireDate), plan.fires.map(\.fireDate).sorted())
        XCTAssertEqual(Set(plan.fires.map(\.identifier)).count, plan.fires.count)
        XCTAssertTrue(plan.fires.allSatisfy { $0.fireDate > now })
    }

    func testPlanIsStableAcrossRuns() {
        // Gleiche Eingabe → gleiche Identifier. Verhindert doppelte Benachrichtigungen nach Updates.
        let alarm = repeating(6, 30, RepeatPreset.allDays)
        let first = planner.plan([alarm], now: date(2026, 12, 3, 22, 0)).fires.map(\.identifier)
        let second = planner.plan([alarm], now: date(2026, 12, 3, 22, 5)).fires.map(\.identifier)
        XCTAssertEqual(first, second)
    }

    func testHorizonLimitsRepeatingAlarms() {
        planner.horizonDays = 3
        let now = date(2026, 12, 3, 22, 0)
        let plan = planner.plan([repeating(6, 30, RepeatPreset.allDays)], now: now)
        XCTAssertEqual(plan.fires.filter { $0.kind == .main }.count, 3)
    }

    // MARK: Identifier

    func testIdentifierRoundTrip() {
        let fire = PlannedFire(alarmID: UUID(), occurrence: date(2026, 12, 4, 6, 30), kind: .echo, index: 3,
                               fireDate: date(2026, 12, 4, 6, 33))
        let parsed = PlannedFire.parse(fire.identifier)
        XCTAssertEqual(parsed?.key, fire.occurrenceKey)
        XCTAssertEqual(parsed?.kind, .echo)
        XCTAssertEqual(parsed?.index, 3)
    }

    func testParseRejectsForeignIdentifiers() {
        XCTAssertNil(PlannedFire.parse("other.123"))
        XCTAssertNil(PlannedFire.parse("wach.maintenance"))
        XCTAssertNil(PlannedFire.parse("wach.not-a-uuid.123.main0"))
    }

    func testOccurrenceKeyNormalizesSubseconds() {
        let id = UUID()
        let base = date(2026, 12, 4, 6, 30)
        let fire = PlannedFire(alarmID: id, occurrence: base.addingTimeInterval(0.4), kind: .main, fireDate: base)
        XCTAssertEqual(PlannedFire.parse(fire.identifier)?.key, OccurrenceKey(alarmID: id, occurrence: base))
        XCTAssertEqual(fire.occurrenceKey, OccurrenceKey(alarmID: id, occurrence: base))
    }

    func testOccurrenceKeyCodableRoundTrip() throws {
        let key = OccurrenceKey(alarmID: UUID(), occurrence: date(2026, 12, 4, 6, 30))
        let data = try JSONEncoder().encode([key])
        XCTAssertEqual(try JSONDecoder().decode([OccurrenceKey].self, from: data), [key])
    }
}

import Foundation

public enum AlarmIssue: Equatable, Sendable {
    case missingMission
    case missingSound
    case oneOffInPast
    case labelTooLong
}

public enum AlarmHint: Equatable, Sendable {
    /// Bis zum Alarm bleibt weniger als 4 Stunden Schlaf. Nur ein Hinweis, keine Blockade.
    case shortSleep(TimeInterval)
}

public struct AlarmValidation: Equatable, Sendable {
    public var issues: [AlarmIssue]
    public var hints: [AlarmHint]
    public var isValid: Bool { issues.isEmpty }

    /// Verbleibender Schlaf, falls er unter 4 Stunden liegt.
    public var shortSleep: TimeInterval? {
        for hint in hints {
            if case .shortSleep(let sleep) = hint { return sleep }
        }
        return nil
    }

    public static let shortSleepThreshold: TimeInterval = 4 * 3600

    public static func validate(_ alarm: Alarm, now: Date, planner: AlarmPlanner) -> AlarmValidation {
        var issues: [AlarmIssue] = []
        var hints: [AlarmHint] = []

        if alarm.missionIDs.isEmpty { issues.append(.missingMission) }
        if alarm.soundName.trimmingCharacters(in: .whitespaces).isEmpty { issues.append(.missingSound) }
        if !alarm.isRepeating && alarm.time <= now { issues.append(.oneOffInPast) }
        if alarm.label.count > Alarm.maxLabelLength { issues.append(.labelTooLong) }

        var enabled = alarm
        enabled.isEnabled = true
        if let next = planner.nextOccurrence(of: enabled, after: now) {
            let sleep = next.timeIntervalSince(now)
            if sleep < shortSleepThreshold { hints.append(.shortSleep(sleep)) }
        }
        return AlarmValidation(issues: issues, hints: hints)
    }
}

/// Wiederholungs-Voreinstellungen des Alarm-Editors.
public enum RepeatPreset: String, CaseIterable, Sendable {
    case once, daily, weekdays, weekend, custom

    public static let workdays: Set<Int> = [2, 3, 4, 5, 6]
    public static let weekendDays: Set<Int> = [1, 7]
    public static let allDays: Set<Int> = Set(1...7)

    /// Die Wochentage der Voreinstellung. `custom` hat keine festen Tage.
    public var weekdays: Set<Int>? {
        switch self {
        case .once: return []
        case .daily: return Self.allDays
        case .weekdays: return Self.workdays
        case .weekend: return Self.weekendDays
        case .custom: return nil
        }
    }

    public init(weekdays: Set<Int>) {
        switch weekdays {
        case []: self = .once
        case Self.allDays: self = .daily
        case Self.workdays: self = .weekdays
        case Self.weekendDays: self = .weekend
        default: self = .custom
        }
    }
}

public enum DurationText {
    /// „7 Std. 42 Min.“, „42 Min.“, „8 Std.“. Angefangene Minuten zählen voll.
    public static func hoursMinutes(_ interval: TimeInterval) -> String {
        let totalMinutes = max(1, Int((interval / 60).rounded(.up)))
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        switch (hours, minutes) {
        case (0, _): return "\(minutes) Min."
        case (_, 0): return "\(hours) Std."
        default: return "\(hours) Std. \(minutes) Min."
        }
    }
}

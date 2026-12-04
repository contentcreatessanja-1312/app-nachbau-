import Foundation

/// Art eines geplanten Termins rund um einen Weckzeitpunkt.
public enum FireKind: String, Codable, CaseIterable, Sendable {
    /// Sanftes Aufwachen: leiser Ton 30 Minuten vor der Weckzeit (nur wenn am Alarm aktiviert).
    case preWake
    /// Stille Vorwarnung („Dein Alarm startet in 2 Minuten.“). Klingelt nicht.
    case notice
    /// Der eigentliche Alarm zur Weckzeit.
    case main
    /// Nachklingeln (nur im Benachrichtigungs-Modus, weil eine Benachrichtigung maximal 30 s klingelt).
    case echo
    /// Backup-Kette: Backup 1 nach 5, Backup 2 nach 10 Minuten (Index 1 und 2).
    case backup
    /// Sicherheitsalarm der Wach-Bestätigung: klingelt, wenn die Bestätigung ausbleibt
    /// (Index = Runde 1, 2, …). Wird nicht vom Planer erzeugt, sondern vom Weckfluss.
    case verify

    /// Öffnet dieser Termin den Weckfluss? Vorwarnungen tun das nicht.
    public var rings: Bool { self != .notice && self != .preWake }

    var sortOrder: Int {
        switch self {
        case .preWake: return -1
        case .notice: return 0
        case .main: return 1
        case .echo: return 2
        case .backup: return 3
        case .verify: return 4
        }
    }
}

/// Ein konkreter Weckzeitpunkt eines Alarms (z. B. „Wecker 1 am 4.12. um 06:30“).
public struct OccurrenceKey: Hashable, Codable, Sendable, RawRepresentable {
    public let alarmID: UUID
    public let occurrence: Date

    public init(alarmID: UUID, occurrence: Date) {
        self.alarmID = alarmID
        // Auf ganze Sekunden normalisiert, damit Schlüssel aus Identifiern und aus
        // berechneten Weckzeiten immer gleich sind.
        self.occurrence = Date(timeIntervalSince1970: occurrence.timeIntervalSince1970.rounded())
    }

    public var rawValue: String {
        "\(alarmID.uuidString).\(Int64(occurrence.timeIntervalSince1970.rounded()))"
    }

    public init?(rawValue: String) {
        let parts = rawValue.split(separator: ".")
        guard parts.count == 2,
              let id = UUID(uuidString: String(parts[0])),
              let seconds = Int64(parts[1]) else { return nil }
        self.init(alarmID: id, occurrence: Date(timeIntervalSince1970: TimeInterval(seconds)))
    }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let key = OccurrenceKey(rawValue: raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                                                    debugDescription: "Ungültiger OccurrenceKey: \(raw)"))
        }
        self = key
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// Ein Termin, der beim System (Benachrichtigung oder AlarmKit) geplant wird.
public struct PlannedFire: Hashable, Sendable, Identifiable {
    public static let identifierPrefix = "wach."

    public let alarmID: UUID
    public let occurrence: Date
    public let kind: FireKind
    /// Laufende Nummer beim Nachklingeln (1, 2, …), sonst 0.
    public let index: Int
    public let fireDate: Date

    public init(alarmID: UUID, occurrence: Date, kind: FireKind, index: Int = 0, fireDate: Date) {
        self.alarmID = alarmID
        self.occurrence = occurrence
        self.kind = kind
        self.index = index
        self.fireDate = fireDate
    }

    public var occurrenceKey: OccurrenceKey { OccurrenceKey(alarmID: alarmID, occurrence: occurrence) }

    /// Eindeutig und deterministisch: derselbe Termin bekommt immer denselben Identifier.
    /// Format: `wach.<Alarm-UUID>.<Weckzeit als Unix-Sekunden>.<art><index>`
    public var identifier: String {
        "\(Self.identifierPrefix)\(occurrenceKey.rawValue).\(kind.rawValue)\(index)"
    }

    public var id: String { identifier }

    /// Liest Alarm, Weckzeitpunkt und Art aus einem Identifier zurück.
    public static func parse(_ identifier: String) -> (key: OccurrenceKey, kind: FireKind, index: Int)? {
        guard identifier.hasPrefix(identifierPrefix) else { return nil }
        let parts = identifier.dropFirst(identifierPrefix.count).split(separator: ".")
        guard parts.count == 3,
              let key = OccurrenceKey(rawValue: "\(parts[0]).\(parts[1])") else { return nil }
        let tail = String(parts[2])
        let letters = tail.prefix { $0.isLetter }
        guard let kind = FireKind(rawValue: String(letters)),
              let index = Int(tail.dropFirst(letters.count)) else { return nil }
        return (key, kind, index)
    }
}

public struct AlarmPlan: Sendable {
    /// Alle Termine, nach Zeit sortiert.
    public let fires: [PlannedFire]
    /// `true`, wenn wegen des Systemlimits nicht alle Weckzeitpunkte im Horizont geplant werden konnten.
    public let isTruncated: Bool
    /// Letzter Weckzeitpunkt, der vollständig geplant ist.
    public let coverageEnd: Date?
}

/// Berechnet, welche Termine beim System geplant sein müssen.
///
/// Reine Logik ohne Systemzugriff, damit sie vollständig testbar ist. Alle Termine werden
/// als konkrete Zeitpunkte (nicht als wiederholende Trigger) geplant. Nur so lässt sich der
/// Backup-Alarm eines einzelnen Morgens gezielt entfernen, wenn die Mission geschafft wurde.
public struct AlarmPlanner: Sendable {
    public var calendar: Calendar
    /// Vorlauf der stillen Vorwarnung.
    public var noticeLead: TimeInterval = 2 * 60
    public var includeNotice: Bool = true
    /// Vorlauf des sanften Aufwachens.
    public var gentleWakeLead: TimeInterval = 30 * 60
    /// Backup-Kette relativ zur Weckzeit: Backup 1 nach 5, Backup 2 nach 10 Minuten.
    public var backupDelays: [TimeInterval] = [5 * 60, 10 * 60]
    /// Abstand des ersten Backups zur Weckzeit.
    public var backupDelay: TimeInterval { backupDelays.first ?? 0 }
    /// Anzahl Nachklingel-Termine im Minutentakt bis zum letzten Backup (0 = aus).
    public var echoCount: Int = 0
    public var echoInterval: TimeInterval = 60
    /// Wie weit im Voraus wiederholende Alarme geplant werden.
    public var horizonDays: Int = 14
    /// iOS erlaubt maximal 64 ausstehende Benachrichtigungen pro App. Wir lassen Reserve.
    public var maxFires: Int = 60

    public init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    /// Wie lange nach der Weckzeit noch Termine zu diesem Weckzeitpunkt folgen.
    var trailingWindow: TimeInterval {
        max(backupDelays.max() ?? 0, TimeInterval(echoCount) * echoInterval)
    }

    // MARK: Weckzeitpunkte

    /// Alle Weckzeitpunkte eines Alarms mit `start < Zeitpunkt <= end`.
    /// Einmalige Alarme werden unabhängig von `end` geliefert, solange sie nach `start` liegen.
    public func occurrences(of alarm: Alarm, after start: Date, through end: Date) -> [Date] {
        guard alarm.isEnabled else { return [] }

        guard alarm.isRepeating else {
            return alarm.time > start ? [alarm.time] : []
        }

        let hm = calendar.dateComponents([.hour, .minute], from: alarm.time)
        guard let hour = hm.hour, let minute = hm.minute else { return [] }

        let firstDay = calendar.startOfDay(for: start)
        let dayCount = Int((end.timeIntervalSince(firstDay) / 86_400).rounded(.up)) + 1
        var result: [Date] = []

        for offset in 0...max(dayCount, 0) {
            guard let day = calendar.date(byAdding: .day, value: offset, to: firstDay) else { continue }
            guard alarm.weekdays.contains(calendar.component(.weekday, from: day)) else { continue }
            guard let occurrence = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day,
                                                 matchingPolicy: .nextTime,
                                                 repeatedTimePolicy: .first,
                                                 direction: .forward)
                    // Fallback, falls der Kalender eine Uhrzeit nicht auflösen kann: lieber
                    // eine Stunde daneben klingeln als gar nicht.
                    ?? calendar.date(byAdding: DateComponents(hour: hour, minute: minute), to: day)
            else { continue }
            if occurrence > start, occurrence <= end, result.last != occurrence {
                result.append(occurrence)
            }
        }
        return result
    }

    /// Nächster Weckzeitpunkt nach `now`, der noch nicht erledigt ist.
    public func nextOccurrence(of alarm: Alarm, after now: Date,
                               excluding done: Set<OccurrenceKey> = []) -> Date? {
        let end = now.addingTimeInterval(TimeInterval(8 + 7) * 86_400)
        return occurrences(of: alarm, after: now, through: end)
            .first { !done.contains(OccurrenceKey(alarmID: alarm.id, occurrence: $0)) }
    }

    /// Nächster Alarm über alle Alarme.
    public func nextRing(in alarms: [Alarm], after now: Date,
                         excluding done: Set<OccurrenceKey> = []) -> (alarm: Alarm, date: Date)? {
        alarms
            .compactMap { alarm in nextOccurrence(of: alarm, after: now, excluding: done).map { (alarm, $0) } }
            .min { $0.1 < $1.1 }
    }

    // MARK: Termine

    /// Termine eines Weckzeitpunkts, unabhängig davon, ob sie schon vorbei sind.
    public func fires(for alarm: Alarm, occurrence: Date) -> [PlannedFire] {
        var fires: [PlannedFire] = []
        if alarm.gentleWakeEnabled {
            fires.append(PlannedFire(alarmID: alarm.id, occurrence: occurrence, kind: .preWake,
                                     fireDate: occurrence.addingTimeInterval(-gentleWakeLead)))
        }
        if includeNotice {
            fires.append(PlannedFire(alarmID: alarm.id, occurrence: occurrence, kind: .notice,
                                     fireDate: occurrence.addingTimeInterval(-noticeLead)))
        }
        fires.append(PlannedFire(alarmID: alarm.id, occurrence: occurrence, kind: .main, fireDate: occurrence))
        let backups = alarm.backupEnabled ? backupDelays : []
        if echoCount > 0 {
            for index in 1...echoCount {
                let offset = TimeInterval(index) * echoInterval
                // Nachklingeln endet mit dem letzten Backup und fällt nie mit einem Backup zusammen.
                if let last = backups.max(), offset >= last { break }
                if backups.contains(offset) { continue }
                fires.append(PlannedFire(alarmID: alarm.id, occurrence: occurrence, kind: .echo,
                                         index: index, fireDate: occurrence.addingTimeInterval(offset)))
            }
        }
        for (number, delay) in backups.enumerated() {
            fires.append(PlannedFire(alarmID: alarm.id, occurrence: occurrence, kind: .backup,
                                     index: number + 1, fireDate: occurrence.addingTimeInterval(delay)))
        }
        return fires
    }

    /// Der vollständige Plan für alle Alarme.
    ///
    /// - Parameter done: Weckzeitpunkte, die schon erledigt sind (Mission geschafft).
    ///   Für sie werden keine Termine mehr geplant, auch kein Backup.
    public func plan(_ alarms: [Alarm], now: Date, excluding done: Set<OccurrenceKey> = []) -> AlarmPlan {
        // Auch Weckzeitpunkte kurz vor `now` betrachten: ihr Backup kann noch ausstehen.
        let start = now.addingTimeInterval(-trailingWindow)
        let end = now.addingTimeInterval(TimeInterval(horizonDays) * 86_400)

        var groups: [(occurrence: Date, fires: [PlannedFire])] = []
        for alarm in alarms {
            for occurrence in occurrences(of: alarm, after: start, through: end) {
                guard !done.contains(OccurrenceKey(alarmID: alarm.id, occurrence: occurrence)) else { continue }
                let upcoming = fires(for: alarm, occurrence: occurrence).filter { $0.fireDate > now }
                if !upcoming.isEmpty { groups.append((occurrence, upcoming)) }
            }
        }
        groups.sort { $0.occurrence < $1.occurrence }

        // Nur ganze Weckzeitpunkte aufnehmen: lieber einen Morgen weniger im Voraus planen
        // als einen Alarm ohne Backup.
        var included: [PlannedFire] = []
        var coverageEnd: Date?
        var truncated = false
        for group in groups {
            if included.count + group.fires.count > maxFires {
                truncated = true
                break
            }
            included.append(contentsOf: group.fires)
            coverageEnd = group.occurrence
        }

        included.sort {
            ($0.fireDate, $0.kind.sortOrder, $0.index) < ($1.fireDate, $1.kind.sortOrder, $1.index)
        }
        return AlarmPlan(fires: included, isTruncated: truncated, coverageEnd: coverageEnd)
    }
}

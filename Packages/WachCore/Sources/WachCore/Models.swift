import Foundation

/// Wie hart Wach! weckt.
public enum WakeLevel: String, Codable, CaseIterable, Sendable {
    case gentle, normal, hard
}

/// Wie der Alarm ausgegeben wird, damit der Partner liegen bleibt.
public enum PartnerMode: String, Codable, CaseIterable, Sendable {
    case off, vibration, headphones, watch
}

public enum Difficulty: String, Codable, CaseIterable, Sendable {
    case easy, medium, hard
}

public enum MissionType: String, Codable, CaseIterable, Sendable {
    case math, shake, photo, memory, steps, toothbrush, light, code

    /// Stabile ID der eingebauten Mission. So bleiben `Alarm.missionIDs`
    /// auch über Neuinstallationen und Updates hinweg gültig.
    public var builtInID: UUID {
        DeterministicUUID.make(from: "wach.mission.\(rawValue)")
    }
}

public struct Alarm: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    /// Bei wiederholenden Alarmen zählen nur Stunde und Minute (im aktuellen Kalender).
    /// Bei einmaligen Alarmen (`weekdays` leer) ist das der exakte Zeitpunkt.
    public var time: Date
    /// Wochentage im Format von `Calendar`: 1 = Sonntag, 2 = Montag … 7 = Samstag.
    /// Leer bedeutet: einmaliger Alarm.
    public var weekdays: Set<Int>
    public var isEnabled: Bool
    public var label: String
    public var soundName: String
    public var wakeLevel: WakeLevel
    public var missionIDs: [UUID]
    public var partnerMode: PartnerMode
    public var backupEnabled: Bool
    /// Sanftes Aufwachen: leiser Ton 30 Minuten vorher, Rampe im Weckscreen. Standard aus.
    public var gentleWakeEnabled: Bool
    public var createdAt: Date

    public static let maxLabelLength = 40
    public static let defaultSoundName = "wach_aufbruch"

    public init(
        id: UUID = UUID(),
        time: Date,
        weekdays: Set<Int> = [],
        isEnabled: Bool = true,
        label: String = "",
        soundName: String = Alarm.defaultSoundName,
        wakeLevel: WakeLevel = .normal,
        missionIDs: [UUID] = [MissionType.math.builtInID],
        partnerMode: PartnerMode = .off,
        backupEnabled: Bool = true,
        gentleWakeEnabled: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.time = time
        self.weekdays = weekdays
        self.isEnabled = isEnabled
        self.label = label
        self.soundName = soundName
        self.wakeLevel = wakeLevel
        self.missionIDs = missionIDs
        self.partnerMode = partnerMode
        self.backupEnabled = backupEnabled
        self.gentleWakeEnabled = gentleWakeEnabled
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, time, weekdays, isEnabled, label, soundName, wakeLevel, missionIDs,
             partnerMode, backupEnabled, gentleWakeEnabled, createdAt
    }

    /// Liest auch Alarme aus älteren Versionen, denen neue Felder fehlen.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        time = try c.decode(Date.self, forKey: .time)
        weekdays = try c.decode(Set<Int>.self, forKey: .weekdays)
        isEnabled = try c.decode(Bool.self, forKey: .isEnabled)
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        soundName = try c.decodeIfPresent(String.self, forKey: .soundName) ?? Alarm.defaultSoundName
        wakeLevel = try c.decodeIfPresent(WakeLevel.self, forKey: .wakeLevel) ?? .normal
        missionIDs = try c.decodeIfPresent([UUID].self, forKey: .missionIDs) ?? [MissionType.math.builtInID]
        partnerMode = (try? c.decodeIfPresent(PartnerMode.self, forKey: .partnerMode)) ?? .off
        backupEnabled = try c.decodeIfPresent(Bool.self, forKey: .backupEnabled) ?? true
        gentleWakeEnabled = try c.decodeIfPresent(Bool.self, forKey: .gentleWakeEnabled) ?? false
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }

    public var isRepeating: Bool { !weekdays.isEmpty }
}

public struct Mission: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var type: MissionType
    public var title: String
    public var subtitle: String
    public var difficulty: Difficulty
    public var priority: Int
    public var isEnabled: Bool
    public var lastUsedAt: Date?

    public init(id: UUID, type: MissionType, title: String, subtitle: String,
                difficulty: Difficulty, priority: Int = 50, isEnabled: Bool = true, lastUsedAt: Date? = nil) {
        self.id = id
        self.type = type
        self.title = title
        self.subtitle = subtitle
        self.difficulty = difficulty
        self.priority = priority
        self.isEnabled = isEnabled
        self.lastUsedAt = lastUsedAt
    }
}

public struct WakeResult: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let alarmID: UUID
    public let date: Date
    public let missionType: MissionType
    public let attempts: Int
    public let duration: TimeInterval
    public let succeeded: Bool
    /// Zeitpunkt der Wach-Bestätigung (5 Minuten nach der Mission), sonst `nil`.
    public let verifiedAt: Date?

    public init(id: UUID = UUID(), alarmID: UUID, date: Date, missionType: MissionType,
                attempts: Int, duration: TimeInterval, succeeded: Bool, verifiedAt: Date? = nil) {
        self.id = id
        self.alarmID = alarmID
        self.date = date
        self.missionType = missionType
        self.attempts = attempts
        self.duration = duration
        self.succeeded = succeeded
        self.verifiedAt = verifiedAt
    }
}

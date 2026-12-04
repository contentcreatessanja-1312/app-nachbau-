import Foundation
import WachCore

/// Einfache Einstellungen und Buchhaltung der Alarm-Engine in UserDefaults.
final class SettingsStore {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private enum Key {
        static let scheduledIdentifiers = "engine.scheduledIdentifiers"
        static let alarmKitIDs = "engine.alarmKitIDs"
        static let doneOccurrences = "engine.doneOccurrences"
        static let lastRepair = "engine.lastRepair"
        static let lastAppVersion = "engine.lastAppVersion"
        static let lastBootDate = "engine.lastBootDate"
        static let homeTimeZoneID = "time.homeTimeZoneID"
        static let timeZonePolicy = "time.policy"
        static let knownTimeZoneID = "time.knownTimeZoneID"
    }

    // MARK: Selbstheilung nach Neustart und Update

    /// Build-Version, mit der zuletzt geplant wurde.
    var lastAppVersion: String? {
        get { defaults.string(forKey: Key.lastAppVersion) }
        set { defaults.set(newValue, forKey: Key.lastAppVersion) }
    }

    /// Zeitpunkt des letzten bekannten Gerätestarts.
    var lastBootDate: Date? {
        get { defaults.object(forKey: Key.lastBootDate) as? Date }
        set { defaults.set(newValue, forKey: Key.lastBootDate) }
    }

    static var currentAppVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "0"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        return "\(version) (\(build))"
    }

    static var currentBootDate: Date {
        Date().addingTimeInterval(-ProcessInfo.processInfo.systemUptime)
    }

    /// Prüft, ob seit dem letzten Start ein Update oder ein Geräteneustart war, und merkt sich den neuen Stand.
    /// Liefert den Grund („update“ oder „reboot“), wenn alle Alarme komplett neu registriert werden sollen.
    func consumeReregisterReason() -> String? {
        let version = Self.currentAppVersion
        let boot = Self.currentBootDate
        defer {
            lastAppVersion = version
            lastBootDate = boot
        }
        guard let lastVersion = lastAppVersion, let lastBoot = lastBootDate else { return nil }
        if lastVersion != version { return "update" }
        // Uptime und Uhrzeit sind nicht sekundengenau; erst ab einer Minute Abweichung ist es ein Neustart.
        if abs(boot.timeIntervalSince(lastBoot)) > 60 { return "reboot" }
        return nil
    }

    // MARK: Zeitzone

    enum TimeZonePolicy: String {
        /// Alarme folgen der Ortszeit (Standard, wie der iPhone-Wecker).
        case local
        /// Alarme bleiben in der Heimatzeit.
        case home
    }

    var timeZonePolicy: TimeZonePolicy {
        get { defaults.string(forKey: Key.timeZonePolicy).flatMap(TimeZonePolicy.init(rawValue:)) ?? .local }
        set { defaults.set(newValue.rawValue, forKey: Key.timeZonePolicy) }
    }

    var homeTimeZoneID: String? {
        get { defaults.string(forKey: Key.homeTimeZoneID) }
        set { defaults.set(newValue, forKey: Key.homeTimeZoneID) }
    }

    /// Zeitzone, in der die App zuletzt lief. Weicht sie ab, wird der Nutzer gefragt.
    var knownTimeZoneID: String? {
        get { defaults.string(forKey: Key.knownTimeZoneID) }
        set { defaults.set(newValue, forKey: Key.knownTimeZoneID) }
    }

    /// Kalender, in dem die Weckzeiten gerechnet werden.
    var alarmCalendar: Calendar {
        var calendar = Calendar.current
        if timeZonePolicy == .home, let id = homeTimeZoneID, let zone = TimeZone(identifier: id) {
            calendar.timeZone = zone
        }
        return calendar
    }

    /// Identifier, die wir zuletzt erfolgreich beim System geplant haben.
    var scheduledIdentifiers: Set<String> {
        get { Set(defaults.stringArray(forKey: Key.scheduledIdentifiers) ?? []) }
        set { defaults.set(Array(newValue).sorted(), forKey: Key.scheduledIdentifiers) }
    }

    /// AlarmKit-UUID → Termin-Identifier.
    var alarmKitIDs: [String: String] {
        get { defaults.dictionary(forKey: Key.alarmKitIDs) as? [String: String] ?? [:] }
        set { defaults.set(newValue, forKey: Key.alarmKitIDs) }
    }

    /// Weckzeitpunkte, die erledigt sind (Mission geschafft). Für sie wird nichts mehr geplant.
    var doneOccurrences: Set<OccurrenceKey> {
        get { Set((defaults.stringArray(forKey: Key.doneOccurrences) ?? []).compactMap(OccurrenceKey.init(rawValue:))) }
        set { defaults.set(newValue.map(\.rawValue).sorted(), forKey: Key.doneOccurrences) }
    }

    func markDone(_ key: OccurrenceKey, now: Date = Date()) {
        // Nur die letzten Tage behalten, damit die Liste nicht wächst.
        let cutoff = now.addingTimeInterval(-3 * 86_400)
        doneOccurrences = doneOccurrences.filter { $0.occurrence > cutoff }.union([key])
    }

    struct RepairInfo: Codable, Equatable {
        let date: Date
        let count: Int
    }

    /// Wann zuletzt verlorene Alarme neu geplant wurden (für den Hinweis an den Nutzer).
    var lastRepair: RepairInfo? {
        get { defaults.data(forKey: Key.lastRepair).flatMap { try? JSONDecoder().decode(RepairInfo.self, from: $0) } }
        set { defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: Key.lastRepair) }
    }
}

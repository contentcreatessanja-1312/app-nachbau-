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

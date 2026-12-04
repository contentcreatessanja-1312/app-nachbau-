import Foundation
import WachCore

/// Speichert Alarme lokal als JSON-Datei.
///
/// Die Datei ist ab dem ersten Entsperren nach einem Neustart lesbar
/// (`completeFileProtectionUntilFirstUserAuthentication`), damit die App Alarme auch
/// nachts im Hintergrund neu planen kann.
@MainActor
final class AlarmStore: ObservableObject {
    @Published private(set) var alarms: [Alarm] = []
    @Published private(set) var lastError: String?

    private let fileURL: URL

    init(fileURL: URL = AlarmStore.defaultURL) {
        self.fileURL = fileURL
        load()
    }

    nonisolated static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Wach", isDirectory: true).appendingPathComponent("alarms.json")
    }

    func alarm(id: UUID) -> Alarm? { alarms.first { $0.id == id } }

    func upsert(_ alarm: Alarm) throws {
        var next = alarms
        if let index = next.firstIndex(where: { $0.id == alarm.id }) {
            next[index] = alarm
        } else {
            next.append(alarm)
        }
        try commit(next)
    }

    func delete(id: UUID) throws {
        try commit(alarms.filter { $0.id != id })
    }

    func setEnabled(_ enabled: Bool, id: UUID) throws {
        guard var alarm = alarm(id: id) else { return }
        alarm.isEnabled = enabled
        try upsert(alarm)
    }

    /// Einmalige Alarme, deren Weckzeit samt Backup vorbei ist, werden ausgeschaltet
    /// (wie beim Systemwecker). Liefert `true`, wenn sich etwas geändert hat.
    @discardableResult
    func disableFinishedOneOffs(now: Date, trailing: TimeInterval) -> Bool {
        var changed = false
        let next = alarms.map { alarm -> Alarm in
            guard alarm.isEnabled, !alarm.isRepeating,
                  alarm.time.addingTimeInterval(trailing) < now else { return alarm }
            var copy = alarm
            copy.isEnabled = false
            changed = true
            return copy
        }
        if changed { try? commit(next) }
        return changed
    }

    private func commit(_ next: [Alarm]) throws {
        let sorted = next.sorted { lhs, rhs in
            let l = Calendar.current.dateComponents([.hour, .minute], from: lhs.time)
            let r = Calendar.current.dateComponents([.hour, .minute], from: rhs.time)
            return (l.hour ?? 0, l.minute ?? 0) < (r.hour ?? 0, r.minute ?? 0)
        }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(sorted)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            alarms = sorted
            lastError = nil
        } catch {
            lastError = "Alarme konnten nicht gespeichert werden: \(error.localizedDescription)"
            throw error
        }
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            alarms = try decoder.decode([Alarm].self, from: Data(contentsOf: fileURL))
        } catch {
            // Datei niemals stillschweigend überschreiben: Kopie sichern und melden.
            let backup = fileURL.deletingPathExtension().appendingPathExtension("corrupt-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.copyItem(at: fileURL, to: backup)
            lastError = "Gespeicherte Alarme konnten nicht gelesen werden. Eine Sicherung liegt unter \(backup.lastPathComponent)."
        }
    }
}

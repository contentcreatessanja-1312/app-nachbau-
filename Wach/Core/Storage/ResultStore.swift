import Foundation
import WachCore

/// Speichert Weckergebnisse lokal als JSON-Datei. Nichts verlässt das Gerät.
@MainActor
final class ResultStore: ObservableObject {
    @Published private(set) var log = WakeResultLog()
    @Published private(set) var lastError: String?

    private let fileURL: URL

    init(fileURL: URL = ResultStore.defaultURL) {
        self.fileURL = fileURL
        load()
    }

    nonisolated static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Wach", isDirectory: true).appendingPathComponent("results.json")
    }

    var results: [WakeResult] { log.results }

    func record(_ result: WakeResult) {
        var next = log
        next.record(result)
        save(next)
    }

    func markVerified(alarmID: UUID, occurrence: Date, at date: Date) {
        var next = log
        next.markVerified(alarmID: alarmID, occurrence: occurrence, at: date)
        save(next)
    }

    func clear() {
        save(WakeResultLog())
    }

    /// CSV-Datei für „Teilen“ (Insights-Export).
    func exportCSV() -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("wach-results.csv")
        do {
            try log.csv().write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            lastError = tr("Export fehlgeschlagen.", "Export failed.")
            return nil
        }
    }

    private func save(_ next: WakeResultLog) {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(next).write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            lastError = nil
        } catch {
            // Das Ergebnis bleibt bis zum Beenden der App im Speicher; Wecken geht vor Statistik.
            lastError = tr("Ergebnis konnte nicht gespeichert werden: \(error.localizedDescription)",
                           "Result could not be saved: \(error.localizedDescription)")
        }
        log = next
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            log = try decoder.decode(WakeResultLog.self, from: Data(contentsOf: fileURL))
        } catch {
            let backup = fileURL.deletingPathExtension().appendingPathExtension("corrupt-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.copyItem(at: fileURL, to: backup)
            lastError = tr("Gespeicherte Ergebnisse konnten nicht gelesen werden. Eine Sicherung liegt unter \(backup.lastPathComponent).", "Saved results could not be read. A backup is at \(backup.lastPathComponent).")
        }
    }
}

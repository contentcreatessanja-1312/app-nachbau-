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
            lastError = "Ergebnis konnte nicht gespeichert werden: \(error.localizedDescription)"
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
            lastError = "Gespeicherte Ergebnisse konnten nicht gelesen werden. Eine Sicherung liegt unter \(backup.lastPathComponent)."
        }
    }
}

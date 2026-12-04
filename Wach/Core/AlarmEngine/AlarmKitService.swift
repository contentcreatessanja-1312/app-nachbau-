#if canImport(AlarmKit)
import Foundation
import SwiftUI
import AlarmKit
import ActivityKit
import AppIntents
import WachCore

/// Systemalarme über AlarmKit (ab iOS 26).
///
/// AlarmKit-Alarme klingeln wie der Apple-Wecker: auch im Stumm-Modus, im Fokus und
/// bei geschlossener App, und zwar so lange, bis der Nutzer reagiert. Deshalb ist AlarmKit
/// der bevorzugte Weg; Benachrichtigungen sind der Fallback.
@available(iOS 26.0, *)
final class AlarmKitService: SystemAlarms {
    private var manager: AlarmManager { AlarmManager.shared }

    var isAuthorized: Bool { manager.authorizationState == .authorized }
    var isDenied: Bool { manager.authorizationState == .denied }

    @discardableResult
    func requestAuthorization() async -> Bool {
        switch manager.authorizationState {
        case .authorized: return true
        case .denied: return false
        case .notDetermined:
            return (try? await manager.requestAuthorization()) == .authorized
        @unknown default:
            return false
        }
    }

    /// IDs aller Alarme, die AlarmKit für diese App kennt.
    func scheduledIDs() -> Set<UUID> {
        Set(((try? manager.alarms) ?? []).map(\.id))
    }

    /// IDs der Alarme, die gerade klingeln.
    func alertingIDs() -> Set<UUID> {
        Set(((try? manager.alarms) ?? []).filter { $0.state == .alerting }.map(\.id))
    }

    func schedule(_ fire: PlannedFire, alarm: WachCore.Alarm) async throws -> UUID {
        let id = DeterministicUUID.make(from: fire.identifier)

        let stop = AlarmButton(text: LocalizedStringResource(stringLiteral: tr("Stopp", "Stop")), textColor: .white, systemImageName: "stop.fill")
        let start = AlarmButton(text: LocalizedStringResource(stringLiteral: tr("Aufstehen", "Get up")), textColor: .black, systemImageName: "sun.max.fill")
        let text: String
        switch fire.kind {
        case .backup: text = tr("Backup-Alarm \(fire.index)", "Backup alarm \(fire.index)")
        case .verify: text = tr("Bist du wirklich wach?", "Are you really awake?")
        default: text = alarm.label.isEmpty ? tr("Aufstehen!", "Get up!") : alarm.label
        }
        let title = LocalizedStringResource(stringLiteral: text)
        let alert = AlarmPresentation.Alert(title: title,
                                            stopButton: stop,
                                            secondaryButton: start,
                                            secondaryButtonBehavior: .custom)
        let attributes = AlarmAttributes<WachAlarmMetadata>(
            presentation: AlarmPresentation(alert: alert),
            metadata: WachAlarmMetadata(identifier: fire.identifier),
            tintColor: Color.wachPrimary
        )
        let configuration = AlarmManager.AlarmConfiguration<WachAlarmMetadata>(
            schedule: .fixed(fire.fireDate),
            attributes: attributes,
            secondaryIntent: OpenWakeFlowIntent(identifier: fire.identifier),
            sound: .named(AlarmSound.fileName(for: alarm, audible: fire.kind == .backup && fire.index >= 2))
        )
        _ = try await manager.schedule(id: id, configuration: configuration)
        return id
    }

    func cancel(_ ids: [UUID]) {
        for id in ids { try? manager.cancel(id: id) }
    }

    /// Beendet einen klingelnden Alarm (nach geschaffter Mission).
    func stop(_ ids: [UUID]) {
        for id in ids { try? manager.stop(id: id) }
    }

    private var observer: Task<Void, Never>?

    func observeAlerting(_ onAlert: @escaping @MainActor (UUID) -> Void) {
        observer?.cancel()
        observer = Task {
            for await alarms in AlarmManager.shared.alarmUpdates {
                for alarm in alarms where alarm.state == .alerting {
                    await onAlert(alarm.id)
                }
            }
        }
    }
}

@available(iOS 26.0, *)
struct WachAlarmMetadata: AlarmMetadata {
    var identifier: String
}

/// Button „Aufstehen“ im Systemalarm: öffnet die App direkt im Weckscreen.
@available(iOS 26.0, *)
struct OpenWakeFlowIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Weckscreen öffnen"
    static var description = IntentDescription("Öffnet Wach! im Weckscreen.")
    static var openAppWhenRun = true
    static var isDiscoverable = false

    @Parameter(title: "Termin")
    var identifier: String

    init() { identifier = "" }

    init(identifier: String) {
        self.identifier = identifier
    }

    func perform() async throws -> some IntentResult {
        let identifier = identifier
        await MainActor.run { WakeRouter.shared.open(identifier: identifier) }
        return .result()
    }
}
#endif

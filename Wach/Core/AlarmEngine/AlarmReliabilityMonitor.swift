import AVFoundation
import UIKit
import UserNotifications
import WachCore

struct ReliabilityCheck: Identifiable, Equatable {
    enum Status: Int, Comparable {
        case ok, warning, critical
        static func < (lhs: Status, rhs: Status) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    enum Fix: Equatable {
        case requestPermissions
        case openSettings
        case openNotificationSettings
    }

    let id: String
    let symbol: String
    let title: String
    let detail: String
    let status: Status
    var fix: Fix?
}

/// Prüft alles, was einen Alarm gefährden kann, und erklärt es in Klartext (Spec 5.6).
@MainActor
final class AlarmReliabilityMonitor: ObservableObject {
    @Published private(set) var checks: [ReliabilityCheck] = []

    var overall: ReliabilityCheck.Status { checks.map(\.status).max() ?? .ok }
    var problems: [ReliabilityCheck] { checks.filter { $0.status != .ok } }

    /// Die drei Zeilen der Home-Karte: Lautstärke, Akku, Fokus.
    var homeRows: [ReliabilityCheck] {
        ["volume", "battery", "focus"].compactMap { id in checks.first { $0.id == id } }
    }

    static let fallbackWarning = "Auf diesem Gerät ist der Alarm weniger zuverlässig. Bitte aktualisiere iOS."

    func refresh(scheduler: AlarmScheduler, alarms: [Alarm], lastRepair: SettingsStore.RepairInfo?) async {
        var result: [ReliabilityCheck] = []
        let settings = await scheduler.notifications.settings()
        let usesSystemAlarms = scheduler.delivery == .alarmKit
        let enabled = alarms.filter(\.isEnabled)

        // AlarmKit-Registrierung
        if usesSystemAlarms {
            result.append(.init(id: "delivery", symbol: "alarm.fill", title: "Systemalarm aktiv",
                                detail: "Klingelt wie der iPhone-Wecker, auch stumm geschaltet und im Fokus.",
                                status: .ok))
        } else if scheduler.supportsSystemAlarms && scheduler.systemAlarmsDenied {
            result.append(.init(id: "delivery", symbol: "alarm", title: "Systemalarme sind aus",
                                detail: "Ohne Systemalarm klingelt Wach! nicht, wenn dein iPhone stumm ist. Erlaube „Wecker & Timer“ in den Einstellungen.",
                                status: .critical, fix: .openSettings))
        } else if scheduler.supportsSystemAlarms {
            result.append(.init(id: "delivery", symbol: "alarm", title: "Systemalarme noch nicht erlaubt",
                                detail: "Damit Wach! auch klingelt, wenn dein iPhone stumm ist.",
                                status: .critical, fix: .requestPermissions))
        } else {
            result.append(.init(id: "delivery", symbol: "exclamationmark.triangle.fill", title: "Älteres iOS",
                                detail: Self.fallbackWarning, status: .warning))
        }

        // Benachrichtigungen
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            if !usesSystemAlarms && settings.soundSetting != .enabled {
                result.append(.init(id: "notifications", symbol: "bell.slash.fill", title: "Ton für Mitteilungen ist aus",
                                    detail: "Ohne Ton kann Wach! dich nicht wecken.",
                                    status: .critical, fix: .openNotificationSettings))
            } else {
                result.append(.init(id: "notifications", symbol: "bell.fill", title: "Benachrichtigungen erlaubt",
                                    detail: "Kein Konto. Keine Cloud.", status: .ok))
            }
        case .denied:
            result.append(.init(id: "notifications", symbol: "bell.slash.fill", title: "Benachrichtigungen sind aus",
                                detail: usesSystemAlarms
                                    ? "Dein Alarm klingelt, aber Vorwarnung und sanftes Aufwachen fehlen."
                                    : "Ohne Benachrichtigungen kann Wach! dich nicht wecken.",
                                status: usesSystemAlarms ? .warning : .critical,
                                fix: .openNotificationSettings))
        default:
            result.append(.init(id: "notifications", symbol: "bell", title: "Benachrichtigungen noch nicht erlaubt",
                                detail: "Wach! braucht Benachrichtigungen, um dich zu wecken.",
                                status: usesSystemAlarms ? .warning : .critical,
                                fix: .requestPermissions))
        }

        // Lautstärke
        let volume = AVAudioSession.sharedInstance().outputVolume
        let percent = Int((volume * 100).rounded())
        if volume < 0.5 {
            result.append(.init(id: "volume", symbol: "speaker.wave.1.fill", title: "Lautstärke \(percent) %",
                                detail: "Unter 50 %. Stell dein iPhone mit den Lautstärketasten lauter.",
                                status: .warning))
        } else {
            result.append(.init(id: "volume", symbol: "speaker.wave.3.fill", title: "Lautstärke \(percent) %",
                                detail: "Laut genug zum Wachwerden.", status: .ok))
        }

        // Akku
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        let charging = [UIDevice.BatteryState.charging, .full].contains(UIDevice.current.batteryState)
        let levelText = level >= 0 ? "\(Int((level * 100).rounded())) %" : "unbekannt"
        if level >= 0 && level < 0.2 && !charging {
            result.append(.init(id: "battery", symbol: "battery.25percent", title: "Akku \(levelText)",
                                detail: "Unter 20 %. Schließ dein iPhone über Nacht ans Ladegerät an.", status: .warning))
        } else {
            result.append(.init(id: "battery", symbol: charging ? "battery.100percent.bolt" : "battery.75percent",
                                title: charging ? "Akku lädt" : "Akku \(levelText)",
                                detail: charging ? "Am Ladegerät, \(levelText)." : "Reicht bis morgen.", status: .ok))
        }

        // Fokus
        if usesSystemAlarms {
            result.append(.init(id: "focus", symbol: "moon.fill", title: "Fokus",
                                detail: "Systemalarme klingeln auch im Fokus und bei „Nicht stören“.", status: .ok))
        } else if settings.timeSensitiveSetting == .enabled {
            result.append(.init(id: "focus", symbol: "moon.fill", title: "Fokus",
                                detail: "Zeitkritische Mitteilungen sind erlaubt und kommen durch den Fokus.", status: .ok))
        } else {
            result.append(.init(id: "focus", symbol: "moon.fill", title: "Fokus kann den Alarm stummschalten",
                                detail: "Erlaube „Zeitkritische Mitteilungen“ für Wach!.",
                                status: .warning, fix: .openNotificationSettings))
        }

        // Partner-Modus / Watch
        let partnerModes = Set(enabled.map(\.partnerMode)).subtracting([.off])
        if partnerModes.contains(.watch) {
            if WatchStatus.shared.isPaired {
                result.append(.init(id: "watch", symbol: "applewatch", title: "Watch gekoppelt",
                                    detail: "Partner-Modus bereit. Trag die Watch nachts und lass das iPhone gesperrt. Backup 2 klingelt zur Sicherheit hörbar.",
                                    status: .ok))
            } else {
                let fallback = AlarmAudioService.headphonesConnected ? "Kopfhörer" : "Vibration"
                result.append(.init(id: "watch", symbol: "applewatch.slash", title: "Watch nicht verbunden",
                                    detail: "Bitte laden oder Kopfhörer anschließen. Fallback: \(fallback).",
                                    status: .warning))
            }
        }
        if partnerModes.contains(.headphones) && !AlarmAudioService.headphonesConnected {
            result.append(.init(id: "headphones", symbol: "headphones", title: "Keine Kopfhörer verbunden",
                                detail: "Fallback: Vibration.", status: .warning))
        }

        // Planung / Selbstheilung
        if let report = scheduler.lastReport {
            if !report.failures.isEmpty {
                result.append(.init(id: "schedule", symbol: "xmark.octagon.fill", title: "Planung unvollständig",
                                    detail: report.failures.joined(separator: "\n"), status: .critical))
            } else if !enabled.isEmpty && report.scheduledCount == 0 {
                result.append(.init(id: "schedule", symbol: "xmark.octagon.fill", title: "Kein Alarm geplant",
                                    detail: "Prüfe Weckzeit und Wochentage.", status: .critical))
            } else if let repair = lastRepair, repair.date > Date().addingTimeInterval(-86_400) {
                result.append(.init(id: "schedule", symbol: "arrow.clockwise", title: "\(repair.count) Termine neu geplant",
                                    detail: "iOS hatte Alarme verworfen. Wach! hat sie wiederhergestellt.",
                                    status: .warning))
            } else if !enabled.isEmpty {
                let until = report.coverageEnd.map { " bis \($0.formatted(.dateTime.weekday(.abbreviated).day().month()))" } ?? ""
                result.append(.init(id: "schedule", symbol: "checkmark.seal.fill", title: "Alle Alarme geplant",
                                    detail: "\(report.scheduledCount) Termine inkl. Backup\(until).", status: .ok))
            }
        }

        checks = result
    }
}

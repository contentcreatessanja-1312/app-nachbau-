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
    let title: String
    let detail: String
    let status: Status
    var fix: Fix?
}

/// Prüft alles, was einen Alarm gefährden kann, und erklärt es in Klartext.
@MainActor
final class AlarmReliabilityMonitor: ObservableObject {
    @Published private(set) var checks: [ReliabilityCheck] = []

    var overall: ReliabilityCheck.Status { checks.map(\.status).max() ?? .ok }

    func refresh(scheduler: AlarmScheduler, hasEnabledAlarms: Bool, lastRepair: SettingsStore.RepairInfo?) async {
        var result: [ReliabilityCheck] = []
        let settings = await scheduler.notifications.settings()
        let usesSystemAlarms = scheduler.delivery == .alarmKit

        // 1. Weckart
        if usesSystemAlarms {
            result.append(.init(id: "delivery", title: "Systemalarm aktiv",
                                detail: "Klingelt wie der iPhone-Wecker, auch im Stumm-Modus und im Fokus.",
                                status: .ok))
        } else if scheduler.supportsSystemAlarms && scheduler.systemAlarmsDenied {
            result.append(.init(id: "delivery", title: "Systemalarme sind aus",
                                detail: "Ohne Systemalarm klingelt Wach! nicht im Stumm-Modus. Erlaube Wecker & Timer in den Einstellungen.",
                                status: .warning, fix: .openSettings))
        } else if scheduler.supportsSystemAlarms {
            result.append(.init(id: "delivery", title: "Systemalarme noch nicht erlaubt",
                                detail: "Damit Wach! auch im Stumm-Modus klingelt.",
                                status: .warning, fix: .requestPermissions))
        } else {
            result.append(.init(id: "delivery", title: "Klingelschalter an lassen",
                                detail: "Auf diesem iOS weckt Wach! über Benachrichtigungen. Im Stumm-Modus vibriert das iPhone nur.",
                                status: .warning))
        }

        // 2. Benachrichtigungen
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            if !usesSystemAlarms && settings.soundSetting != .enabled {
                result.append(.init(id: "notifications", title: "Ton für Mitteilungen ist aus",
                                    detail: "Ohne Ton kann Wach! dich nicht wecken.",
                                    status: .critical, fix: .openNotificationSettings))
            } else if !usesSystemAlarms && settings.timeSensitiveSetting != .enabled {
                result.append(.init(id: "notifications", title: "Zeitkritische Mitteilungen sind aus",
                                    detail: "Ein Fokus könnte deinen Alarm stummschalten.",
                                    status: .warning, fix: .openNotificationSettings))
            } else {
                result.append(.init(id: "notifications", title: "Benachrichtigungen erlaubt",
                                    detail: "Kein Konto. Keine Cloud.", status: .ok))
            }
        case .denied:
            result.append(.init(id: "notifications", title: "Benachrichtigungen sind aus",
                                detail: usesSystemAlarms
                                    ? "Dein Alarm klingelt, aber die Vorwarnung fehlt."
                                    : "Ohne Benachrichtigungen kann Wach! dich nicht wecken.",
                                status: usesSystemAlarms ? .warning : .critical,
                                fix: .openNotificationSettings))
        default:
            result.append(.init(id: "notifications", title: "Benachrichtigungen noch nicht erlaubt",
                                detail: "Wach! braucht Benachrichtigungen, um dich zu wecken.",
                                status: usesSystemAlarms ? .warning : .critical,
                                fix: .requestPermissions))
        }

        // 3. Lautstärke
        let volume = AVAudioSession.sharedInstance().outputVolume
        if volume < 0.5 {
            result.append(.init(id: "volume", title: "Lautstärke unter 50 %",
                                detail: "Stell dein iPhone mit den Lautstärketasten lauter.",
                                status: .warning))
        } else {
            result.append(.init(id: "volume", title: "Lautstärke \(Int((volume * 100).rounded())) %",
                                detail: "Laut genug zum Wachwerden.", status: .ok))
        }

        // 4. Akku
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        let charging = [UIDevice.BatteryState.charging, .full].contains(UIDevice.current.batteryState)
        if level >= 0 && level < 0.2 && !charging {
            result.append(.init(id: "battery", title: "Akku unter 20 %",
                                detail: "Schließ dein iPhone über Nacht ans Ladegerät an.", status: .warning))
        } else {
            result.append(.init(id: "battery", title: charging ? "Lädt" : "Akku ausreichend",
                                detail: level >= 0 ? "\(Int((level * 100).rounded())) % geladen." : "Akkustand nicht verfügbar.",
                                status: .ok))
        }

        // 5. Planung
        if let report = scheduler.lastReport {
            if !report.failures.isEmpty {
                result.append(.init(id: "schedule", title: "Planung unvollständig",
                                    detail: report.failures.joined(separator: "\n"), status: .critical))
            } else if hasEnabledAlarms && report.scheduledCount == 0 {
                result.append(.init(id: "schedule", title: "Kein Alarm geplant",
                                    detail: "Prüfe Weckzeit und Wochentage.", status: .critical))
            } else if let repair = lastRepair, repair.date > Date().addingTimeInterval(-86_400) {
                result.append(.init(id: "schedule", title: "\(repair.count) Termine neu geplant",
                                    detail: "iOS hatte Alarme verworfen. Wach! hat sie wiederhergestellt.",
                                    status: .warning))
            } else if hasEnabledAlarms {
                let until = report.coverageEnd.map { " bis \($0.formatted(.dateTime.weekday(.abbreviated).day().month()))" } ?? ""
                result.append(.init(id: "schedule", title: "Alle Alarme geplant",
                                    detail: "\(report.scheduledCount) Termine inkl. Backup\(until).", status: .ok))
            }
        }

        checks = result
    }
}

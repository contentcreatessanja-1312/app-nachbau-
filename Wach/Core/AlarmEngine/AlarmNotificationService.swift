import Foundation
import UserNotifications
import WachCore

/// Plant Termine als lokale Benachrichtigungen.
///
/// Wird genutzt für die stille Vorwarnung, für den Wartungshinweis und als vollständiger
/// Fallback, wenn AlarmKit nicht verfügbar oder nicht erlaubt ist.
final class AlarmNotificationService {
    static let alarmCategory = "ALARM"
    static let noticeCategory = "ALARM_NOTICE"
    static let startMissionAction = "START_MISSION"
    static let maintenanceIdentifier = "wach.maintenance"

    enum UserInfoKey {
        static let identifier = "wachIdentifier"
    }

    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    // MARK: Berechtigung

    func registerCategories() {
        let start = UNNotificationAction(identifier: Self.startMissionAction,
                                         title: "Aufstehen",
                                         options: [.foreground])
        let alarm = UNNotificationCategory(identifier: Self.alarmCategory,
                                           actions: [start],
                                           intentIdentifiers: [],
                                           options: [.customDismissAction])
        let notice = UNNotificationCategory(identifier: Self.noticeCategory,
                                            actions: [],
                                            intentIdentifiers: [],
                                            options: [])
        center.setNotificationCategories([alarm, notice])
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func settings() async -> UNNotificationSettings {
        await center.notificationSettings()
    }

    // MARK: Planung

    func pendingIdentifiers() async -> Set<String> {
        let requests = await center.pendingNotificationRequests()
        // Nur echte Termine; der Wartungshinweis wird separat verwaltet.
        return Set(requests.map(\.identifier).filter { PlannedFire.parse($0) != nil })
    }

    func schedule(_ fire: PlannedFire, alarm: Alarm, calendar: Calendar = .current) async throws {
        let content = UNMutableNotificationContent()
        content.userInfo = [UserInfoKey.identifier: fire.identifier]
        content.threadIdentifier = "wach.\(alarm.id.uuidString)"
        let time = fire.occurrence.formatted(date: .omitted, time: .shortened)

        switch fire.kind {
        case .preWake:
            content.title = "Sanftes Aufwachen"
            content.body = "In 30 Minuten klingelt dein Alarm (\(time))."
            // Leiser, weicher Ton; im Partner-Modus nur Haptik.
            content.sound = alarm.partnerMode == .off
                ? UNNotificationSound(named: UNNotificationSoundName("wach_morgenlicht.wav"))
                : UNNotificationSound(named: UNNotificationSoundName(AlarmSound.silentFileName))
            content.interruptionLevel = .active
            content.categoryIdentifier = Self.noticeCategory
        case .notice:
            content.title = "Gleich geht’s los"
            content.body = "Dein Alarm startet in 2 Minuten."
            content.sound = nil
            content.interruptionLevel = .active
            content.categoryIdentifier = Self.noticeCategory
        case .main, .echo, .backup:
            content.title = fire.kind == .backup ? "Backup-Alarm \(fire.index) · \(time)" : "Aufstehen! · \(time)"
            content.body = alarm.label.isEmpty
                ? "Tippe, um den Alarm mit deiner Mission zu beenden."
                : "\(alarm.label) · Tippe, um den Alarm zu beenden."
            content.sound = Self.sound(for: alarm, audible: fire.kind == .backup && fire.index >= 2)
            // Durchbricht den Fokus, wenn der Nutzer zeitkritische Mitteilungen erlaubt.
            content.interruptionLevel = .timeSensitive
            content.relevanceScore = 1
            content.categoryIdentifier = Self.alarmCategory
        }

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fire.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        try await center.add(UNNotificationRequest(identifier: fire.identifier, content: content, trigger: trigger))
    }

    func remove(_ identifiers: [String]) {
        guard !identifiers.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    /// Entfernt angezeigte Alarm-Benachrichtigungen eines erledigten Weckzeitpunkts.
    func removeDelivered(for key: OccurrenceKey) async {
        let delivered = await center.deliveredNotifications()
        let ids = delivered.map(\.request.identifier).filter { PlannedFire.parse($0)?.key == key }
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    /// Klingelnde Termine der letzten Minuten, die angezeigt, aber noch nicht erledigt sind.
    func recentlyDeliveredRinging(since: Date) async -> [String] {
        await center.deliveredNotifications()
            .filter { $0.date >= since }
            .map(\.request.identifier)
            .filter { PlannedFire.parse($0)?.kind.rings == true }
    }

    /// Erinnerung, die App zu öffnen, bevor die geplanten Alarme ausgehen.
    /// Nur nötig, wenn das 64er-Limit von iOS den Planungshorizont verkürzt hat.
    func scheduleMaintenanceReminder(at date: Date?) async {
        center.removePendingNotificationRequests(withIdentifiers: [Self.maintenanceIdentifier])
        guard let date, date > Date() else { return }
        let content = UNMutableNotificationContent()
        content.title = "Wach! braucht dich kurz"
        content.body = "Öffne die App einmal, damit deine nächsten Alarme sicher geplant bleiben."
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let request = UNNotificationRequest(identifier: Self.maintenanceIdentifier, content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
        try? await center.add(request)
    }

    static func sound(for alarm: Alarm, audible: Bool = false) -> UNNotificationSound? {
        UNNotificationSound(named: UNNotificationSoundName(AlarmSound.fileName(for: alarm, audible: audible)))
    }
}

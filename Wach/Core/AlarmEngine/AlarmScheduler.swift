import Foundation
import WachCore

/// Systemalarme (AlarmKit). Als Protokoll, damit der Scheduler ohne Verfügbarkeits-Checks
/// auskommt und auf iOS 17–25 einfach ohne Systemalarme läuft.
protocol SystemAlarms: AnyObject {
    var isAuthorized: Bool { get }
    var isDenied: Bool { get }
    func requestAuthorization() async -> Bool
    func scheduledIDs() -> Set<UUID>
    func alertingIDs() -> Set<UUID>
    func schedule(_ fire: PlannedFire, alarm: Alarm) async throws -> UUID
    func cancel(_ ids: [UUID])
    func stop(_ ids: [UUID])
    /// Meldet Alarme, die zu klingeln beginnen, während die App läuft.
    func observeAlerting(_ onAlert: @escaping @MainActor (UUID) -> Void)
}

/// Herz der Alarm-Engine.
///
/// Berechnet aus den gespeicherten Alarmen den Soll-Plan, gleicht ihn mit dem ab, was beim
/// System wirklich geplant ist, plant Fehlendes nach und entfernt Veraltetes.
/// Läuft bei jedem App-Start, bei Rückkehr in den Vordergrund, nach jeder Änderung und nach
/// Zeit- oder Zeitzonenwechseln. Aufrufe werden nacheinander abgearbeitet, nie parallel.
@MainActor
final class AlarmScheduler: ObservableObject {
    enum Delivery: Equatable {
        /// Systemalarme über AlarmKit, Benachrichtigungen nur für die stille Vorwarnung.
        case alarmKit
        /// Alles über lokale Benachrichtigungen, mit Nachklingeln.
        case notifications
    }

    struct Report: Equatable {
        var date: Date
        var delivery: Delivery
        var scheduledCount: Int
        var coverageEnd: Date?
        var isTruncated: Bool
        /// Termine, die das System verloren hatte und die neu geplant wurden.
        var repairedCount: Int
        var failures: [String]
    }

    @Published private(set) var lastReport: Report?
    @Published private(set) var delivery: Delivery = .notifications

    let notifications: AlarmNotificationService
    private let settings: SettingsStore
    private let systemAlarms: SystemAlarms?
    private var queue: Task<Report, Never>?

    init(settings: SettingsStore, notifications: AlarmNotificationService = AlarmNotificationService()) {
        self.settings = settings
        self.notifications = notifications
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            systemAlarms = AlarmKitService()
        } else {
            systemAlarms = nil
        }
        #else
        systemAlarms = nil
        #endif
        delivery = currentDelivery()

        systemAlarms?.observeAlerting { [weak self] id in
            guard let self, let identifier = self.settings.alarmKitIDs[id.uuidString] else { return }
            WakeRouter.shared.open(identifier: identifier)
        }
    }

    // MARK: Berechtigungen

    var supportsSystemAlarms: Bool { systemAlarms != nil }
    var systemAlarmsAuthorized: Bool { systemAlarms?.isAuthorized ?? false }
    var systemAlarmsDenied: Bool { systemAlarms?.isDenied ?? false }

    /// Fragt nach Systemalarmen (iOS 26+) und Benachrichtigungen.
    func requestAuthorizations() async {
        notifications.registerCategories()
        if let systemAlarms { _ = await systemAlarms.requestAuthorization() }
        _ = await notifications.requestAuthorization()
        delivery = currentDelivery()
    }

    private func currentDelivery() -> Delivery {
        systemAlarmsAuthorized ? .alarmKit : .notifications
    }

    /// Kalender für die Planung. Liefert die App; bei „Heimatzeit“ hat er die Heimat-Zeitzone.
    var calendarProvider: () -> Calendar = { .current }

    func planner(for delivery: Delivery) -> AlarmPlanner {
        var planner = AlarmPlanner(calendar: calendarProvider())
        switch delivery {
        case .alarmKit:
            // Systemalarme klingeln dauerhaft, Nachklingeln ist unnötig. Die Vorwarnungen
            // (Benachrichtigungen) bleiben unter dem 64er-Limit.
            planner.echoCount = 0
            planner.maxFires = 150
        case .notifications:
            // Eine Benachrichtigung klingelt höchstens 30 Sekunden. Deshalb jede Minute
            // nachklingeln, bis zum zweiten Backup (Minuten 1–9 ohne die 5).
            planner.echoCount = 9
            planner.maxFires = 60
        }
        return planner
    }

    // MARK: Planen

    /// - Parameter reregister: Alles beim System entfernen und frisch registrieren
    ///   (nach Geräteneustart oder App-Update, Spec 6.4).
    @discardableResult
    func reschedule(_ alarms: [Alarm], reregister: Bool = false) async -> Report {
        let previous = queue
        let task = Task { @MainActor in
            _ = await previous?.value
            return await self.performReschedule(alarms, reregister: reregister)
        }
        queue = task
        return await task.value
    }

    private func performReschedule(_ alarms: [Alarm], reregister: Bool) async -> Report {
        let now = Date()
        if reregister {
            notifications.remove(Array(await notifications.pendingIdentifiers()))
            if let systemAlarms {
                let alerting = systemAlarms.alertingIDs()
                systemAlarms.cancel(Array(systemAlarms.scheduledIDs().subtracting(alerting)))
                settings.alarmKitIDs = settings.alarmKitIDs.filter { key, _ in
                    UUID(uuidString: key).map { alerting.contains($0) } ?? false
                }
            }
            // Frisch registrierte Termine gelten nicht als „verloren“.
            settings.scheduledIdentifiers = []
        }
        let delivery = currentDelivery()
        self.delivery = delivery

        let plan = planner(for: delivery).plan(alarms, now: now, excluding: settings.doneOccurrences)
        var alarmsByID = Dictionary(alarms.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // Sicherheitsalarm der Wach-Bestätigung (Spec 9) gehört zum Soll-Plan, solange sie aussteht.
        var plannedFires = plan.fires
        if let pending = settings.pendingVerification, pending.fireDate > now.addingTimeInterval(-60) {
            plannedFires.append(PlannedFire(alarmID: pending.key.alarmID, occurrence: pending.key.occurrence,
                                            kind: .verify, index: pending.round, fireDate: pending.fireDate))
            if alarmsByID[pending.key.alarmID] == nil {
                alarmsByID[pending.key.alarmID] = Alarm(id: pending.key.alarmID, time: pending.key.occurrence)
            }
        }
        let useSystemAlarms = delivery == .alarmKit && systemAlarms != nil

        // Ist-Zustand beim System.
        let pendingNotifications = await notifications.pendingIdentifiers()
        var kitMap = settings.alarmKitIDs
        var pendingKit: Set<String> = []
        var alerting: Set<UUID> = []
        if let systemAlarms {
            let kitIDs = systemAlarms.scheduledIDs()
            alerting = systemAlarms.alertingIDs()
            // Unbekannte Systemalarme (z. B. aus einer abgebrochenen Planung) entfernen,
            // aber nie einen, der gerade klingelt.
            let known = Set(kitMap.keys.compactMap(UUID.init(uuidString:)))
            systemAlarms.cancel(Array(kitIDs.subtracting(known).subtracting(alerting)))
            kitMap = kitMap.filter { key, _ in UUID(uuidString: key).map { kitIDs.contains($0) } ?? false }
            pendingKit = Set(kitMap.values)
        }

        // Soll-Zustand je Kanal.
        let wantsKit: (PlannedFire) -> Bool = { useSystemAlarms && $0.kind.rings }
        let previous = settings.scheduledIdentifiers
        let notificationResult = AlarmReconciler.reconcile(plan: plannedFires.filter { !wantsKit($0) },
                                                          pending: pendingNotifications,
                                                          previouslyScheduled: previous)
        let kitResult = AlarmReconciler.reconcile(plan: plannedFires.filter(wantsKit),
                                                 pending: pendingKit,
                                                 previouslyScheduled: previous)
        let allPending = pendingNotifications.union(pendingKit)
        let vanished = (notificationResult.toSchedule + kitResult.toSchedule)
            .filter { previous.contains($0.identifier) && !allPending.contains($0.identifier) }

        // Veraltetes entfernen.
        notifications.remove(notificationResult.toRemove)
        if let systemAlarms {
            let reverse = Dictionary(kitMap.map { ($0.value, $0.key) }, uniquingKeysWith: { first, _ in first })
            let ids = kitResult.toRemove.compactMap { reverse[$0] }
            let removable = ids.compactMap(UUID.init(uuidString:)).filter { !alerting.contains($0) }
            systemAlarms.cancel(removable)
            for id in removable { kitMap[id.uuidString] = nil }
        }

        // Fehlendes planen.
        var failures: [String] = []
        for fire in kitResult.toSchedule {
            guard let alarm = alarmsByID[fire.alarmID], let systemAlarms else { continue }
            do {
                let id = try await systemAlarms.schedule(fire, alarm: alarm)
                kitMap[id.uuidString] = fire.identifier
            } catch {
                // Niemals still scheitern: auf eine Benachrichtigung ausweichen.
                failures.append("Systemalarm \(fire.fireDate.formatted()): \(error.localizedDescription)")
                do {
                    try await notifications.schedule(fire, alarm: alarm)
                } catch {
                    failures.append("Benachrichtigung \(fire.fireDate.formatted()): \(error.localizedDescription)")
                }
            }
        }
        for fire in notificationResult.toSchedule {
            guard let alarm = alarmsByID[fire.alarmID] else { continue }
            do {
                try await notifications.schedule(fire, alarm: alarm)
            } catch {
                failures.append("Benachrichtigung \(fire.fireDate.formatted()): \(error.localizedDescription)")
            }
        }

        // Kontrolle: was liegt jetzt wirklich beim System?
        let finalNotifications = await notifications.pendingIdentifiers()
        let finalKitIDs = systemAlarms?.scheduledIDs() ?? []
        kitMap = kitMap.filter { key, _ in UUID(uuidString: key).map { finalKitIDs.contains($0) } ?? false }
        let finalPending = finalNotifications.union(kitMap.values)
        let missing = plannedFires.filter { !finalPending.contains($0.identifier) }
        if !missing.isEmpty && failures.isEmpty {
            failures.append("\(missing.count) Termine konnten nicht geplant werden.")
        }

        settings.alarmKitIDs = kitMap
        settings.scheduledIdentifiers = Set(plannedFires.map(\.identifier)).intersection(finalPending)
        if !vanished.isEmpty {
            settings.lastRepair = .init(date: now, count: vanished.count)
        }

        // Hat das 64er-Limit den Horizont verkürzt, erinnern wir rechtzeitig ans Öffnen der App.
        let reminder = plan.isTruncated ? plan.coverageEnd?.addingTimeInterval(-12 * 3600) : nil
        await notifications.scheduleMaintenanceReminder(at: reminder.flatMap { $0 > now.addingTimeInterval(3600) ? $0 : nil })

        let report = Report(date: now,
                            delivery: delivery,
                            scheduledCount: plannedFires.count - missing.count,
                            coverageEnd: plan.coverageEnd,
                            isTruncated: plan.isTruncated,
                            repairedCount: vanished.count,
                            failures: failures)
        lastReport = report
        return report
    }

    // MARK: Weckfluss

    /// Ein Weckzeitpunkt ist erledigt: Klingeln stoppen, Nachklingeln und Backup entfernen.
    func markDone(_ key: OccurrenceKey, alarms: [Alarm]) async {
        settings.markDone(key)

        if let systemAlarms {
            let ids = settings.alarmKitIDs
                .filter { PlannedFire.parse($0.value)?.key == key }
                .compactMap { UUID(uuidString: $0.key) }
            systemAlarms.stop(ids)
            systemAlarms.cancel(ids)
        }
        let pending = await notifications.pendingIdentifiers()
        notifications.remove(pending.filter { PlannedFire.parse($0)?.key == key }.sorted())
        await notifications.removeDelivered(for: key)

        await reschedule(alarms)
    }

    /// Termin, der gerade klingelt und noch nicht erledigt ist (z. B. nach App-Start).
    func currentlyRinging() async -> String? {
        let done = settings.doneOccurrences
        var candidates: [String] = []
        if let systemAlarms {
            let map = settings.alarmKitIDs
            candidates += systemAlarms.alertingIDs().compactMap { map[$0.uuidString] }
        }
        // Benachrichtigungen der letzten 10 Minuten (Alarm + Nachklingeln + Backup).
        candidates += await notifications.recentlyDeliveredRinging(since: Date().addingTimeInterval(-10 * 60))
        return candidates.first { id in
            guard let key = PlannedFire.parse(id)?.key else { return false }
            return !done.contains(key)
        }
    }

    /// Stoppt nur das Klingeln eines Systemalarms (die App übernimmt dann im Vordergrund).
    func silenceSystemAlarms(for key: OccurrenceKey) {
        guard let systemAlarms else { return }
        let ids = settings.alarmKitIDs
            .filter { PlannedFire.parse($0.value)?.key == key }
            .compactMap { UUID(uuidString: $0.key) }
        systemAlarms.stop(Array(systemAlarms.alertingIDs().intersection(ids)))
    }
}

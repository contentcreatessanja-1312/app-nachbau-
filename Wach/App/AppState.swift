import Combine
import SwiftUI
import UIKit
import WachCore

/// Ein Alarm klingelt gerade und wartet auf den Nutzer.
struct RingingSession: Identifiable, Equatable {
    let identifier: String
    let key: OccurrenceKey
    let alarm: Alarm
    let startedAt: Date

    var id: String { key.rawValue }
}

@MainActor
final class AppState: ObservableObject {
    let settings: SettingsStore
    let store: AlarmStore
    let scheduler: AlarmScheduler
    let reliability = AlarmReliabilityMonitor()
    let audio = AlarmAudioService()

    @Published var ringing: RingingSession?
    /// Kurzer Hinweis oben im Home-Screen (z. B. „2 Alarme wurden neu geplant“).
    @Published var banner: String?

    private var cancellables: Set<AnyCancellable> = []

    init() {
        settings = SettingsStore()
        store = AlarmStore()
        scheduler = AlarmScheduler(settings: settings)

        // Änderungen der Unterobjekte an die Oberfläche durchreichen.
        for publisher in [store.objectWillChange.eraseToAnyPublisher(),
                          scheduler.objectWillChange.eraseToAnyPublisher(),
                          reliability.objectWillChange.eraseToAnyPublisher()] {
            publisher.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        }

        WakeRouter.shared.$pendingIdentifier
            .compactMap { $0 }
            .receive(on: RunLoop.main)
            .sink { [weak self] identifier in
                WakeRouter.shared.pendingIdentifier = nil
                self?.openRinging(identifier: identifier)
            }
            .store(in: &cancellables)

        // Uhrzeit, Zeitzone oder Tag geändert: neu planen, damit nichts doppelt oder gar nicht klingelt.
        let center = NotificationCenter.default
        Publishers.MergeMany(
            center.publisher(for: .NSSystemClockDidChange),
            center.publisher(for: .NSSystemTimeZoneDidChange),
            center.publisher(for: UIApplication.significantTimeChangeNotification)
        )
        .debounce(for: .seconds(1), scheduler: RunLoop.main)
        .sink { [weak self] _ in Task { await self?.refresh() } }
        .store(in: &cancellables)
    }

    var alarms: [Alarm] { store.alarms }

    var nextRing: (alarm: Alarm, date: Date)? {
        scheduler.planner(for: scheduler.delivery)
            .nextRing(in: store.alarms, after: Date(), excluding: settings.doneOccurrences)
    }

    // MARK: Abgleich

    /// Plant alles neu, prüft die Zuverlässigkeit und öffnet einen Alarm, der gerade klingelt.
    func refresh() async {
        let trailing = scheduler.planner(for: scheduler.delivery).backupDelay + 60
        store.disableFinishedOneOffs(now: Date(), trailing: trailing)

        let report = await scheduler.reschedule(store.alarms)
        if report.repairedCount > 0 {
            banner = report.repairedCount == 1
                ? "Ein Alarm war verschwunden und wurde neu geplant."
                : "\(report.repairedCount) Alarm-Termine waren verschwunden und wurden neu geplant."
        }
        await reliability.refresh(scheduler: scheduler,
                                  hasEnabledAlarms: store.alarms.contains(where: \.isEnabled),
                                  lastRepair: settings.lastRepair)

        if ringing == nil, let identifier = await scheduler.currentlyRinging() {
            openRinging(identifier: identifier)
        }
    }

    // MARK: Alarme bearbeiten

    func save(_ alarm: Alarm) async throws {
        try store.upsert(alarm)
        await ensurePermissions()
        await refresh()
    }

    func delete(id: UUID) async {
        try? store.delete(id: id)
        await refresh()
    }

    func setEnabled(_ enabled: Bool, id: UUID) async {
        try? store.setEnabled(enabled, id: id)
        if enabled { await ensurePermissions() }
        await refresh()
    }

    /// Einmaliger Alarm in einer Minute, um die Engine auf dem echten Gerät zu prüfen.
    func createTestAlarm() async throws {
        let time = Date(timeIntervalSince1970: (Date().timeIntervalSince1970 + 60).rounded(.down))
        try await save(Alarm(time: time, label: "Test-Alarm"))
    }

    func requestPermissions() async {
        await scheduler.requestAuthorizations()
        await refresh()
    }

    private func ensurePermissions() async {
        let settings = await scheduler.notifications.settings()
        let needsNotifications = settings.authorizationStatus == .notDetermined
        let needsSystemAlarms = scheduler.supportsSystemAlarms
            && !scheduler.systemAlarmsAuthorized && !scheduler.systemAlarmsDenied
        if needsNotifications || needsSystemAlarms {
            await scheduler.requestAuthorizations()
        }
    }

    // MARK: Weckfluss

    func openRinging(identifier: String) {
        guard let parsed = PlannedFire.parse(identifier), parsed.kind.rings else { return }
        guard !settings.doneOccurrences.contains(parsed.key) else { return }
        if let current = ringing, current.key == parsed.key { return }

        // Auch wenn der Alarm inzwischen gelöscht wurde: wecken geht vor.
        let alarm = store.alarm(id: parsed.key.alarmID)
            ?? Alarm(id: parsed.key.alarmID, time: parsed.key.occurrence)

        // Der Systemalarm darf verstummen, weil jetzt die App klingelt. Das Backup bleibt geplant.
        scheduler.silenceSystemAlarms(for: parsed.key)
        audio.start(for: alarm)
        ringing = RingingSession(identifier: identifier, key: parsed.key, alarm: alarm, startedAt: Date())
    }

    /// Nutzer ist wach: Klingeln stoppen, Backup entfernen, Ergebnis merken.
    func completeWake() async {
        guard let session = ringing else { return }
        audio.stop()
        ringing = nil
        await scheduler.markDone(session.key, alarms: store.alarms)
        await refresh()
    }
}

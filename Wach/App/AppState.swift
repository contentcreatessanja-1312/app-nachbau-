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
    /// Die Zeitzone hat sich geändert: Nutzer wählt Orts- oder Heimatzeit.
    @Published var timeZoneQuestion: TimeZoneQuestion?

    struct TimeZoneQuestion: Identifiable, Equatable {
        let homeID: String
        let localID: String
        var id: String { homeID + "→" + localID }

        var homeName: String { TimeZone(identifier: homeID)?.localizedName(for: .generic, locale: .current) ?? homeID }
        var localName: String { TimeZone(identifier: localID)?.localizedName(for: .generic, locale: .current) ?? localID }
    }

    private var didCheckReregister = false

    private var cancellables: Set<AnyCancellable> = []

    init() {
        settings = SettingsStore()
        store = AlarmStore()
        scheduler = AlarmScheduler(settings: settings)
        let settingsStore = self.settings
        scheduler.calendarProvider = { settingsStore.alarmCalendar }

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
        let planner = scheduler.planner(for: scheduler.delivery)
        let trailing = (planner.backupDelays.max() ?? 0) + 60
        store.disableFinishedOneOffs(now: Date(), trailing: trailing)
        checkTimeZone()

        // Nach Update oder Neustart alles frisch beim System registrieren (Spec: Selbstheilung).
        var reregister = false
        if !didCheckReregister {
            didCheckReregister = true
            reregister = settings.consumeReregisterReason() != nil
        }

        let report = await scheduler.reschedule(store.alarms, reregister: reregister)
        if report.repairedCount > 0 {
            banner = report.repairedCount == 1
                ? "Ein Alarm war verschwunden und wurde neu geplant."
                : "\(report.repairedCount) Alarm-Termine waren verschwunden und wurden neu geplant."
        }
        await reliability.refresh(scheduler: scheduler,
                                  alarms: store.alarms,
                                  lastRepair: settings.lastRepair)

        if ringing == nil, let identifier = await scheduler.currentlyRinging() {
            openRinging(identifier: identifier)
        }
    }

    // MARK: Zeitzone

    private func checkTimeZone() {
        let current = TimeZone.current.identifier
        guard let known = settings.knownTimeZoneID else {
            settings.knownTimeZoneID = current
            settings.homeTimeZoneID = settings.homeTimeZoneID ?? current
            return
        }
        guard known != current, timeZoneQuestion == nil else { return }
        let home = settings.homeTimeZoneID ?? known
        if home == current {
            // Zurück zu Hause: wieder Ortszeit, keine Frage nötig.
            settings.knownTimeZoneID = current
            settings.timeZonePolicy = .local
            return
        }
        // Gefragt wird nur, wenn es Alarme gibt, die das betrifft.
        guard store.alarms.contains(where: \.isEnabled) else {
            settings.knownTimeZoneID = current
            return
        }
        // Bis zur Antwort bleibt die Heimatzeit: so verschiebt sich kein Alarm unbemerkt.
        settings.timeZonePolicy = .home
        timeZoneQuestion = TimeZoneQuestion(homeID: home, localID: current)
    }

    func answerTimeZone(useLocal: Bool) async {
        guard let question = timeZoneQuestion else { return }
        settings.knownTimeZoneID = question.localID
        settings.timeZonePolicy = useLocal ? .local : .home
        if useLocal { settings.homeTimeZoneID = question.homeID }
        timeZoneQuestion = nil
        await refresh()
    }

    // MARK: Alarme bearbeiten

    func save(_ alarm: Alarm) async throws {
        try store.upsert(alarm)
        await ensurePermissions()
        await refresh()
    }

    func duplicate(_ alarm: Alarm) async {
        var copy = Alarm(time: alarm.time, weekdays: alarm.weekdays, isEnabled: false, label: alarm.label,
                         soundName: alarm.soundName, wakeLevel: alarm.wakeLevel, missionIDs: alarm.missionIDs,
                         partnerMode: alarm.partnerMode, backupEnabled: alarm.backupEnabled,
                         gentleWakeEnabled: alarm.gentleWakeEnabled)
        if copy.label.count + 8 <= Alarm.maxLabelLength && !copy.label.isEmpty { copy.label += " (Kopie)" }
        try? store.upsert(copy)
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

import Combine
import SwiftUI
import UIKit
import WachCore

/// Ein Alarm klingelt gerade und wartet auf den Nutzer. Der Ablauf selbst steckt im `model`.
struct RingingSession: Identifiable, Equatable {
    let identifier: String
    let key: OccurrenceKey
    let alarm: Alarm
    let startedAt: Date
    let isTest: Bool
    let model: WakeFlowModel

    var id: String { key.rawValue }

    static func == (lhs: RingingSession, rhs: RingingSession) -> Bool { lhs.id == rhs.id }
}

@MainActor
final class AppState: ObservableObject {
    let settings: SettingsStore
    let store: AlarmStore
    let results: ResultStore
    let purchases: PurchaseManager
    let scheduler: AlarmScheduler
    let reliability = AlarmReliabilityMonitor()
    let audio = AlarmAudioService()

    @Published var ringing: RingingSession?
    /// Kurzer Hinweis oben im Home-Screen (z. B. „2 Alarme wurden neu geplant“).
    @Published var banner: String?
    /// Die Zeitzone hat sich geändert: Nutzer wählt Orts- oder Heimatzeit.
    @Published var timeZoneQuestion: TimeZoneQuestion?
    @Published var showPaywall = false
    @Published var onboardingDone: Bool
    /// Ausgewählter Tab (für Sprünge aus dem Onboarding und aus Einstellungen).
    @Published var selectedTab: Tab = .home

    enum Tab: Hashable { case home, alarms, insights, settings }

    struct TimeZoneQuestion: Identifiable, Equatable {
        let homeID: String
        let localID: String
        var id: String { homeID + "→" + localID }

        var homeName: String { TimeZone(identifier: homeID)?.localizedName(for: .generic, locale: .current) ?? homeID }
        var localName: String { TimeZone(identifier: localID)?.localizedName(for: .generic, locale: .current) ?? localID }
    }

    private var didCheckReregister = false
    private var cancellables: Set<AnyCancellable> = []

    init(settings: SettingsStore? = nil, store: AlarmStore? = nil, results: ResultStore? = nil) {
        let settings = settings ?? SettingsStore()
        self.settings = settings
        self.store = store ?? AlarmStore()
        self.results = results ?? ResultStore()
        purchases = PurchaseManager()
        scheduler = AlarmScheduler(settings: settings)
        onboardingDone = settings.onboardingDone
        _ = settings.installDate
        let settingsStore = self.settings
        scheduler.calendarProvider = { settingsStore.alarmCalendar }

        // Änderungen der Unterobjekte an die Oberfläche durchreichen.
        for publisher in [self.store.objectWillChange.eraseToAnyPublisher(),
                          self.results.objectWillChange.eraseToAnyPublisher(),
                          purchases.objectWillChange.eraseToAnyPublisher(),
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

    // MARK: Zugang (Spec 5.9, 14)

    /// Ergebnisse ohne Test-Alarme.
    var countedResults: [WakeResult] {
        let tests = settings.testAlarmIDs
        return results.results.filter { !tests.contains($0.alarmID) }
    }

    var access: AccessPolicy {
        AccessPolicy(isPremium: purchases.isPremium,
                     successfulWakes: countedResults.filter(\.succeeded).count,
                     installDate: settings.installDate,
                     now: Date())
    }

    var stats: WakeStats { WakeStats.compute(countedResults, now: Date()) }

    /// Darf ein weiterer Alarm eingeschaltet werden?
    func canEnableAnotherAlarm(excluding id: UUID? = nil) -> Bool {
        guard let limit = access.maxEnabledAlarms else { return true }
        return store.alarms.filter { $0.isEnabled && $0.id != id }.count < limit
    }

    // MARK: Abgleich

    /// Plant alles neu, prüft die Zuverlässigkeit und öffnet einen Alarm, der gerade klingelt.
    func refresh() async {
        let planner = scheduler.planner(for: scheduler.delivery)
        let trailing = (planner.backupDelays.max() ?? 0) + 60
        recordMissedWakes(planner: planner, trailing: trailing)
        store.disableFinishedOneOffs(now: Date(), trailing: trailing)
        checkTimeZone()

        // Nach Update oder Neustart alles frisch beim System registrieren (Spec 6.4).
        var reregister = false
        if !didCheckReregister {
            didCheckReregister = true
            reregister = settings.consumeReregisterReason() != nil
        }

        let report = await scheduler.reschedule(store.alarms, reregister: reregister)
        if report.repairedCount > 0 {
            banner = trCount(report.repairedCount,
                             "Ein Alarm war verschwunden und wurde neu geplant.",
                             "%d Alarm-Termine waren verschwunden und wurden neu geplant.",
                             "An alarm had disappeared and was rescheduled.",
                             "%d alarm times had disappeared and were rescheduled.")
        }
        await reliability.refresh(scheduler: scheduler, alarms: store.alarms, lastRepair: settings.lastRepair)

        if ringing == nil, let identifier = await scheduler.currentlyRinging() {
            openRinging(identifier: identifier)
        }
        if ringing == nil, settings.pendingVerification != nil {
            resumeVerificationIfNeeded()
        }
        checkPaywall()
    }

    /// Weckzeitpunkte der letzten 24 Stunden, die ohne Mission vorbeigingen, zählen als verpasst.
    /// So bleibt die Statistik ehrlich (Spec 15: `alarm_missed`).
    private func recordMissedWakes(planner: AlarmPlanner, trailing: TimeInterval) {
        let now = Date()
        let done = settings.doneOccurrences
        let tests = settings.testAlarmIDs
        for alarm in store.alarms where alarm.isEnabled && !tests.contains(alarm.id) {
            let occurrences = planner.occurrences(of: alarm, after: now.addingTimeInterval(-86_400),
                                                  through: now.addingTimeInterval(-trailing - 15 * 60))
            for occurrence in occurrences {
                let key = OccurrenceKey(alarmID: alarm.id, occurrence: occurrence)
                guard !done.contains(key), ringing?.key != key,
                      !results.log.hasResult(alarmID: alarm.id, occurrence: key.occurrence) else { continue }
                results.record(WakeResult(alarmID: alarm.id, date: key.occurrence,
                                          missionType: .math,
                                          attempts: 0, duration: 0, succeeded: false))
                Analytics.shared.track(.alarmMissed)
            }
        }
    }

    private func checkPaywall() {
        guard onboardingDone, ringing == nil, access.shouldShowPaywall(alreadyShown: settings.paywallShown) else { return }
        settings.paywallShown = true
        showPaywall = true
        Analytics.shared.track(.paywallShown, ["trigger": "three_wakes"])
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

    /// Neuer Alarm mit den Standardwerten aus den Einstellungen.
    func newAlarmTemplate(time: Date) -> Alarm {
        let defaults = settings.alarmDefaults
        let allowed = access.allowedMissions
        let enabledMissions = settings.missions.filter { $0.isEnabled && allowed.contains($0.type) }.map(\.type)
        let missions = enabledMissions.isEmpty ? [MissionType.math] : enabledMissions
        return Alarm(time: time, weekdays: RepeatPreset.workdays, label: "",
                     soundName: defaults.soundName, wakeLevel: defaults.wakeLevel,
                     missionIDs: missions.map(\.builtInID),
                     partnerMode: access.partnerModeAvailable ? defaults.partnerMode : .off,
                     backupEnabled: defaults.backupEnabled, gentleWakeEnabled: defaults.gentleWakeEnabled)
    }

    func save(_ alarm: Alarm) async throws {
        let previous = store.alarm(id: alarm.id)
        let isNew = previous == nil
        var alarm = alarm
        // Kostenloses Limit: ein neu aktivierter Alarm wird inaktiv gespeichert, die Paywall erklärt warum.
        // Bereits aktive Alarme werden nie automatisch abgeschaltet.
        if alarm.isEnabled, previous?.isEnabled != true, !canEnableAnotherAlarm(excluding: alarm.id) {
            alarm.isEnabled = false
            showPaywall = true
        }
        try store.upsert(alarm)
        Analytics.shared.track(isNew ? .alarmCreated : .settingsChanged,
                               ["wake_level": alarm.wakeLevel.rawValue, "partner_mode": alarm.partnerMode.rawValue])
        await ensurePermissions()
        await refresh()
    }

    func duplicate(_ alarm: Alarm) async {
        var copy = Alarm(time: alarm.time, weekdays: alarm.weekdays, isEnabled: false, label: alarm.label,
                         soundName: alarm.soundName, wakeLevel: alarm.wakeLevel, missionIDs: alarm.missionIDs,
                         partnerMode: alarm.partnerMode, backupEnabled: alarm.backupEnabled,
                         gentleWakeEnabled: alarm.gentleWakeEnabled)
        let suffix = tr(" (Kopie)", " (copy)")
        if !copy.label.isEmpty && copy.label.count + suffix.count <= Alarm.maxLabelLength { copy.label += suffix }
        try? store.upsert(copy)
        await refresh()
    }

    func delete(id: UUID) async {
        try? store.delete(id: id)
        await refresh()
    }

    /// - Returns: `false`, wenn das kostenlose Limit erreicht ist (dann wird die Paywall gezeigt).
    @discardableResult
    func setEnabled(_ enabled: Bool, id: UUID) async -> Bool {
        if enabled && !canEnableAnotherAlarm(excluding: id) {
            showPaywall = true
            Analytics.shared.track(.paywallShown, ["trigger": "alarm_limit"])
            return false
        }
        try? store.setEnabled(enabled, id: id)
        if enabled {
            Analytics.shared.track(.alarmEnabled)
            await ensurePermissions()
        }
        await refresh()
        return true
    }

    /// Einmaliger Test-Alarm (Alarm-Check und Onboarding). Zählt nicht in die Statistik.
    @discardableResult
    func createTestAlarm(in seconds: TimeInterval = 60) async throws -> Date {
        let time = Date(timeIntervalSince1970: (Date().timeIntervalSince1970 + seconds).rounded(.up))
        var alarm = newAlarmTemplate(time: time)
        alarm.weekdays = []
        alarm.label = tr("Test-Alarm", "Test alarm")
        alarm.wakeLevel = .gentle
        alarm.missionIDs = [MissionType.math.builtInID]
        alarm.partnerMode = .off
        alarm.backupEnabled = true
        alarm.gentleWakeEnabled = false
        settings.testAlarmIDs.insert(alarm.id)
        try store.upsert(alarm)
        await ensurePermissions()
        await refresh()
        return time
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

    // MARK: Onboarding

    func finishOnboarding() {
        settings.onboardingDone = true
        onboardingDone = true
        Analytics.shared.track(.onboardingCompleted)
    }

    // MARK: Missionen

    func updateMissions(_ change: (inout [Mission]) -> Void) {
        var missions = settings.missions
        change(&missions)
        settings.missions = missions
        objectWillChange.send()
    }

    /// Missionen für einen Weckvorgang (Spec 8).
    private func missions(for alarm: Alarm, isTest: Bool) -> [MissionType] {
        let count = alarm.wakeLevel.missionCount
        if isTest { return [.math] }
        let alarmTypes = Set(MissionCatalog.types.filter { alarm.missionIDs.contains($0.builtInID) })
        var allowed = alarmTypes.intersection(access.allowedMissions)
        if settings.wakeCode == nil { allowed.remove(.code) }
        if allowed.isEmpty { allowed = [.math] }
        return MissionEngine.select(count: count, from: settings.missions, allowed: allowed,
                                    recent: settings.recentMissions)
    }

    // MARK: Weckfluss

    func openRinging(identifier: String) {
        guard let parsed = PlannedFire.parse(identifier), parsed.kind.rings else { return }

        // Sicherheitsalarm der Wach-Bestätigung.
        if parsed.kind == .verify {
            scheduler.silenceSystemAlarms(for: parsed.key)
            if let current = ringing, current.key == parsed.key {
                current.model.verificationAlarmFired()
            } else {
                resumeVerificationIfNeeded(ringNow: true)
            }
            return
        }

        guard !settings.doneOccurrences.contains(parsed.key) else { return }
        if let current = ringing, current.key == parsed.key {
            // Backup klingelt, während die Mission läuft: Systemalarm stumm, App wird laut.
            scheduler.silenceSystemAlarms(for: parsed.key)
            audio.escalate()
            return
        }

        // Auch wenn der Alarm inzwischen gelöscht wurde: wecken geht vor.
        let alarm = store.alarm(id: parsed.key.alarmID)
            ?? Alarm(id: parsed.key.alarmID, time: parsed.key.occurrence)
        let isTest = settings.testAlarmIDs.contains(alarm.id)

        // Der Systemalarm darf verstummen, weil jetzt die App klingelt. Die Backups bleiben geplant.
        scheduler.silenceSystemAlarms(for: parsed.key)
        audio.start(for: alarm)
        let model = WakeFlowModel(alarm: alarm, key: parsed.key, missions: missions(for: alarm, isTest: isTest),
                                  startedAt: Date(), app: self)
        ringing = RingingSession(identifier: identifier, key: parsed.key, alarm: alarm, startedAt: Date(),
                                 isTest: isTest, model: model)
        Analytics.shared.track(.alarmFired, ["wake_level": alarm.wakeLevel.rawValue,
                                             "partner_mode": alarm.partnerMode.rawValue])
    }

    /// Nach Neustart der App: offene Wach-Bestätigung fortsetzen.
    private func resumeVerificationIfNeeded(ringNow: Bool = false) {
        guard ringing == nil, let pending = settings.pendingVerification else { return }
        // Älter als eine Stunde: nicht mehr sinnvoll.
        guard pending.fireDate > Date().addingTimeInterval(-3600) else {
            settings.pendingVerification = nil
            return
        }
        let alarm = store.alarm(id: pending.key.alarmID) ?? Alarm(id: pending.key.alarmID, time: pending.key.occurrence)
        let shouldRing = ringNow || pending.fireDate <= Date()
        let flow = shouldRing
            ? VerificationFlow.ringing(failures: pending.failures + (ringNow ? 1 : 0), round: pending.round)
            : VerificationFlow(start: pending.fireDate.addingTimeInterval(-VerificationFlow.waitDuration - VerificationFlow.confirmWindow),
                               failures: pending.failures, round: pending.round)
        let model = WakeFlowModel(alarm: alarm, key: pending.key, verification: flow, app: self)
        ringing = RingingSession(identifier: pending.key.rawValue, key: pending.key, alarm: alarm, startedAt: Date(),
                                 isTest: settings.testAlarmIDs.contains(alarm.id), model: model)
        if shouldRing { model.startVerificationRinging() }
    }

    /// Alle Missionen geschafft. Gibt zurück, ob jetzt die Wach-Bestätigung folgt.
    func missionsCompleted(_ flow: WakeFlow, missions: [MissionType], session key: OccurrenceKey, alarm: Alarm) async -> Bool {
        audio.stop()
        let isTest = settings.testAlarmIDs.contains(alarm.id)
        if !isTest, let result = flow.result(alarmID: alarm.id, occurrence: key.occurrence) {
            results.record(result)
            updateMissions { list in
                for type in Set(missions) {
                    if let i = list.firstIndex(where: { $0.type == type }) {
                        MissionEngine.learn(&list[i], attempts: flow.attempts, succeeded: true, at: Date())
                    }
                }
            }
            settings.recentMissions = missions.reversed() + settings.recentMissions
        }
        Analytics.shared.track(.alarmCompleted, ["attempts": String(flow.attempts)])
        await scheduler.markDone(key, alarms: store.alarms)

        let verify = !isTest && access.verificationAvailable && settings.alarmDefaults.verificationEnabled
        if verify {
            Analytics.shared.track(.verificationStarted)
        }
        return verify
    }

    /// Wach-Bestätigung hat sich geändert: Sicherheitsalarm passend planen.
    func verificationChanged(_ flow: VerificationFlow, key: OccurrenceKey) async {
        if flow.isVerified {
            settings.pendingVerification = nil
        } else {
            settings.pendingVerification = .init(key: key, round: flow.round, failures: flow.failures,
                                                 fireDate: flow.safetyAlarmDate ?? Date().addingTimeInterval(-120))
        }
        await scheduler.reschedule(store.alarms)
    }

    func verified(key: OccurrenceKey, at date: Date) async {
        audio.stop()
        results.markVerified(alarmID: key.alarmID, occurrence: key.occurrence, at: date)
        settings.pendingVerification = nil
        Analytics.shared.track(.verificationSuccess)
        await scheduler.reschedule(store.alarms)
    }

    /// Notausstieg: Alarm, Backups und Bestätigung dieses Morgens enden sofort.
    func emergencyExit(_ flow: WakeFlow?, key: OccurrenceKey, alarm: Alarm) async {
        audio.stop()
        let isTest = settings.testAlarmIDs.contains(alarm.id)
        if !isTest, let flow, let result = flow.result(alarmID: alarm.id, occurrence: key.occurrence) {
            results.record(result)
            Analytics.shared.track(.missionFailed, ["reason": "emergency_exit"])
        }
        settings.pendingVerification = nil
        ringing = nil
        banner = tr("Alarm über den Notausstieg beendet. Die Backup-Alarme für heute sind entfernt.",
                    "Alarm ended via emergency exit. Today's backup alarms were removed.")
        await scheduler.markDone(key, alarms: store.alarms)
        await refresh()
    }

    func closeWake() async {
        audio.stop()
        if let session = ringing, session.isTest {
            // Test-Alarm aufräumen.
            try? store.delete(id: session.alarm.id)
        }
        ringing = nil
        await refresh()
    }

    // MARK: Zurücksetzen

    func resetApp() async {
        for alarm in store.alarms { try? store.delete(id: alarm.id) }
        results.clear()
        settings.resetAll()
        _ = settings.installDate
        await scheduler.reschedule([], reregister: true)
        onboardingDone = false
        selectedTab = .home
        await refresh()
    }
}

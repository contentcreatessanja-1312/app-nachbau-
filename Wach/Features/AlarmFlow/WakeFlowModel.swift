import Foundation
import UIKit
import WachCore

/// Steuert einen Weckvorgang: Missionen, Zeitlimit, Ton, Haptik, Wach-Bestätigung (Spec 5.7, 9, 12).
@MainActor
final class WakeFlowModel: ObservableObject {
    enum Stage: Equatable {
        case missions
        case verification
        case done(Outcome)
    }

    struct Outcome: Equatable {
        let finishedAt: Date
        let verified: Bool
        let comparison: WakeResultLog.Comparison?
    }

    enum Feedback: Equatable {
        case wrong(String)
        case simplified
        case timedOut(simplified: Bool)
        case correct

        var text: String {
            switch self {
            case .wrong(let text): return text
            case .simplified:
                return tr("Drei Fehlversuche. Die Aufgabe wird leichter, der Alarm lauter.",
                          "Three misses. The task gets easier, the alarm louder.")
            case .timedOut(let simplified):
                return simplified
                    ? tr("Zeit abgelaufen. Die Aufgabe wird leichter, der Alarm lauter.",
                         "Time's up. The task gets easier, the alarm louder.")
                    : tr("Zeit abgelaufen. Neuer Versuch.", "Time's up. Try again.")
            case .correct: return tr("Richtig. Weiter so.", "Correct. Keep going.")
            }
        }

        var isError: Bool { self != .correct }
    }

    let alarm: Alarm
    let key: OccurrenceKey
    @Published private(set) var stage: Stage
    @Published private(set) var flow: WakeFlow
    @Published private(set) var missions: [MissionType]
    /// Barrierefreie Alternative der aktuellen Mission.
    @Published var useAlternative = false
    @Published private(set) var feedback: Feedback?
    /// Zählt Fehlversuche, damit Ansichten schütteln können.
    @Published private(set) var errorCount = 0
    /// Wechselt bei jeder neuen Mission oder jedem Neustart der Mission (setzt Missionsansichten zurück).
    @Published private(set) var missionRun = 0
    @Published private(set) var verification: VerificationFlow?
    @Published private(set) var now = Date()

    private unowned let app: AppState
    private var timer: Timer?
    private let haptics = UINotificationFeedbackGenerator()
    private var isFinishing = false

    /// Neuer Weckvorgang ab dem Klingeln.
    init(alarm: Alarm, key: OccurrenceKey, missions: [MissionType], startedAt: Date, app: AppState) {
        self.alarm = alarm
        self.key = key
        self.app = app
        let list = missions.isEmpty ? [MissionType.math] : missions
        self.missions = list
        flow = WakeFlow(wakeLevel: alarm.wakeLevel, missionType: list[0], ringStartedAt: startedAt, missionCount: list.count)
        stage = .missions
        flow.timeLimit = Self.timeLimit(for: list[0])
        Analytics.shared.track(.missionStarted, ["mission_type": list[0].rawValue])
    }

    /// Fortsetzen einer offenen Wach-Bestätigung (nach App-Neustart oder Sicherheitsalarm).
    init(alarm: Alarm, key: OccurrenceKey, verification: VerificationFlow, app: AppState) {
        self.alarm = alarm
        self.key = key
        self.app = app
        missions = [.math]
        flow = WakeFlow(wakeLevel: .gentle, ringStartedAt: Date())
        self.verification = verification
        stage = .verification
    }

    static func timeLimit(for type: MissionType) -> TimeInterval {
        switch type {
        case .math, .shake, .code: return WakeFlow.missionTimeLimit
        case .memory: return MemoryGame.timeLimit
        case .photo, .toothbrush, .light: return 120
        case .steps: return 120
        }
    }

    var currentMission: MissionType {
        missions[min(flow.missionIndex ?? missions.count - 1, missions.count - 1)]
    }

    var missionNumber: Int { min((flow.missionIndex ?? missions.count - 1) + 1, missions.count) }
    var difficulty: Difficulty { flow.difficulty }
    var remaining: TimeInterval { flow.remainingTime(at: now) }

    // MARK: Lebenszyklus

    func start() {
        guard timer == nil else { return }
        haptics.prepare()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        now = Date()
        switch stage {
        case .missions:
            guard !flow.isFinished, flow.remainingTime(at: now) <= 0 else { return }
            let effect = flow.handle(.timedOut, at: now)
            if case .failed(let simplified) = effect {
                feedback = .timedOut(simplified: simplified)
                errorCount += 1
                missionRun += 1
                haptics.notificationOccurred(.error)
                if simplified { app.audio.escalate() } else { app.audio.restore() }
                Analytics.shared.track(.missionFailed, ["mission_type": currentMission.rawValue, "reason": "timeout"])
            }
        case .verification:
            guard var verification else { return }
            let effect = verification.tick(now: now)
            self.verification = verification
            switch effect {
            case .showConfirm:
                haptics.notificationOccurred(.warning)
            case .ring:
                startVerificationRinging()
                Analytics.shared.track(.verificationFailed)
                Task { await app.verificationChanged(verification, key: key) }
            default:
                break
            }
        case .done:
            break
        }
    }

    // MARK: Missionen melden Ergebnisse

    /// Nutzer interagiert: Ton leiser, aber nie still.
    func userInteracted() {
        app.audio.duck()
    }

    func reportFailure(_ message: String) {
        guard stage == .missions else { return }
        let effect = flow.handle(.answered(correct: false), at: Date())
        errorCount += 1
        haptics.notificationOccurred(.error)
        if case .failed(let simplified) = effect {
            feedback = simplified ? .simplified : .wrong(message)
            if simplified {
                missionRun += 1
                app.audio.escalate()
            }
        }
        Analytics.shared.track(.missionFailed, ["mission_type": currentMission.rawValue])
    }

    func reportSuccess() {
        guard stage == .missions, !isFinishing else { return }
        let finished = currentMission
        let effect = flow.handle(.answered(correct: true), at: Date())
        haptics.notificationOccurred(.success)
        Analytics.shared.track(.missionCompleted, ["mission_type": finished.rawValue, "attempts": String(flow.attempts)])
        switch effect {
        case .nextMission:
            feedback = .correct
            useAlternative = false
            flow.timeLimit = Self.timeLimit(for: currentMission)
            missionRun += 1
            Analytics.shared.track(.missionStarted, ["mission_type": currentMission.rawValue])
        case .completed:
            finishMissions()
        default:
            break
        }
    }

    /// Wechsel zur barrierefreien Alternative oder Fallback (z. B. Kamera verweigert). Kein Fehlversuch.
    func switchToAlternative() {
        useAlternative = true
        flow.restartMissionTimer(at: Date())
        missionRun += 1
    }

    /// Mission nicht möglich (z. B. Kamera verweigert): Diese Runde wird Rechnen (Spec 7).
    func fallBackToMath() {
        guard let index = flow.missionIndex else { return }
        missions[index] = .math
        flow.timeLimit = Self.timeLimit(for: .math)
        flow.restartMissionTimer(at: Date())
        missionRun += 1
    }

    private func finishMissions() {
        isFinishing = true
        let flow = self.flow
        let missions = self.missions
        Task {
            let verify = await app.missionsCompleted(flow, missions: missions, session: key, alarm: alarm)
            isFinishing = false
            if verify {
                let verification = VerificationFlow(start: Date())
                self.verification = verification
                stage = .verification
                await app.verificationChanged(verification, key: key)
            } else {
                complete(verified: false)
            }
        }
    }

    // MARK: Wach-Bestätigung

    func startVerificationRinging() {
        app.audio.start(for: alarm)
        app.audio.setVolume(verification?.ringVolume ?? 0.4)
        haptics.notificationOccurred(.error)
    }

    /// Der Sicherheitsalarm hat geklingelt, während die App lief. Er gewinnt immer: Die App klingelt jetzt.
    func verificationAlarmFired() {
        guard let current = verification, !current.isVerified else { return }
        if case .ringing = current.phase { return }
        let ringing = VerificationFlow.ringing(failures: current.failures + 1, round: current.round)
        verification = ringing
        stage = .verification
        startVerificationRinging()
        Task { await app.verificationChanged(ringing, key: key) }
    }

    func confirmAwake() {
        guard var verification else { return }
        let effect = verification.confirm(now: Date())
        self.verification = verification
        switch effect {
        case .verified:
            haptics.notificationOccurred(.success)
            Task {
                await app.verified(key: key, at: Date())
                complete(verified: true)
            }
        case .restarted:
            app.audio.stop()
            haptics.notificationOccurred(.success)
            Task { await app.verificationChanged(verification, key: key) }
        default:
            break
        }
    }

    // MARK: Ende

    private func complete(verified: Bool) {
        stop()
        app.audio.stop()
        let comparison = app.results.results
            .last { $0.alarmID == alarm.id && abs($0.date.timeIntervalSince(key.occurrence)) < 1 }
            .flatMap { app.results.log.comparison(for: $0) }
        stage = .done(Outcome(finishedAt: Date(), verified: verified, comparison: comparison))
    }

    func emergencyExit() {
        stop()
        haptics.notificationOccurred(.warning)
        let flow: WakeFlow?
        if stage == .missions {
            var copy = self.flow
            copy.handle(.emergencyExit, at: Date())
            flow = copy
        } else {
            flow = nil
        }
        Task { await app.emergencyExit(flow, key: key, alarm: alarm) }
    }
}

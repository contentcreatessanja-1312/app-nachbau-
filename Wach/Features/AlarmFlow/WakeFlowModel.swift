import Foundation
import UIKit
import WachCore

/// Steuert Missionen, Timer, Ton und Haptik eines Weckvorgangs.
@MainActor
final class WakeFlowModel: ObservableObject {
    enum Feedback: Equatable {
        case wrong
        case simplified
        case timedOut(simplified: Bool)
        case correct

        var text: String {
            switch self {
            case .wrong: return "Nicht ganz. Rechne noch einmal."
            case .simplified: return "Drei Fehlversuche. Hier ist eine leichtere Aufgabe. Der Alarm wird lauter."
            case .timedOut(let simplified):
                return simplified
                    ? "Zeit abgelaufen. Hier ist eine leichtere Aufgabe. Der Alarm wird lauter."
                    : "Zeit abgelaufen. Hier ist eine neue Aufgabe."
            case .correct: return "Richtig. Weiter so."
            }
        }

        var isError: Bool { self != .correct }
    }

    @Published private(set) var flow: WakeFlow
    @Published private(set) var problem: MathProblem
    @Published private(set) var input = ""
    @Published private(set) var feedback: Feedback?
    /// Zählt Fehlversuche hoch, damit die Ansicht das Eingabefeld schütteln kann.
    @Published private(set) var errorCount = 0

    private let audio: AlarmAudioService
    private let onFinish: (WakeFlow) -> Void
    private var timer: Timer?
    private let errorHaptics = UINotificationFeedbackGenerator()
    private let keyHaptics = UIImpactFeedbackGenerator(style: .light)

    init(session: RingingSession, audio: AlarmAudioService, onFinish: @escaping (WakeFlow) -> Void) {
        let flow = WakeFlow(wakeLevel: session.alarm.wakeLevel, missionType: .math, ringStartedAt: session.startedAt)
        self.flow = flow
        self.problem = MathProblem.make(flow.difficulty)
        self.audio = audio
        self.onFinish = onFinish
    }

    var missionNumber: Int { (flow.missionIndex ?? flow.missionCount - 1) + 1 }

    func start() {
        guard timer == nil else { return }
        errorHaptics.prepare()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard !flow.isFinished, flow.remainingTime(at: Date()) <= 0 else { return }
        let effect = flow.handle(.timedOut, at: Date())
        if case .failed(let simplified) = effect {
            input = ""
            problem = MathProblem.make(flow.difficulty)
            feedback = .timedOut(simplified: simplified)
            errorCount += 1
            errorHaptics.notificationOccurred(.error)
            if simplified { audio.escalate() } else { audio.restore() }
        }
    }

    // MARK: Eingabe

    func type(_ digit: Int) {
        guard !flow.isFinished, input.count < MathProblem.maxAnswerDigits else { return }
        if input == "0" { input = "" }
        input += String(digit)
        if feedback?.isError == true { feedback = nil }
        keyHaptics.impactOccurred()
        audio.duck()
    }

    func deleteLast() {
        guard !input.isEmpty else { return }
        input.removeLast()
        keyHaptics.impactOccurred()
    }

    func submit() {
        guard !flow.isFinished, !input.isEmpty else { return }
        let correct = problem.isCorrect(input)
        let effect = flow.handle(.answered(correct: correct), at: Date())
        input = ""
        switch effect {
        case .failed(let simplified):
            errorCount += 1
            errorHaptics.notificationOccurred(.error)
            feedback = simplified ? .simplified : .wrong
            if simplified {
                problem = MathProblem.make(flow.difficulty)
                audio.escalate()
            }
        case .nextMission:
            errorHaptics.notificationOccurred(.success)
            feedback = .correct
            problem = MathProblem.make(flow.difficulty)
        case .completed:
            errorHaptics.notificationOccurred(.success)
            finish()
        case .aborted, .ignored:
            break
        }
    }

    func emergencyExit() {
        guard flow.handle(.emergencyExit, at: Date()) == .aborted else { return }
        errorHaptics.notificationOccurred(.warning)
        finish()
    }

    private func finish() {
        stop()
        onFinish(flow)
    }
}

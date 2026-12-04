import SwiftUI
import UIKit
import WachCore

/// Vollbild-Weckfluss (Spec 5.7). Kann nicht weggewischt werden; nur Erfolg oder Notausstieg beenden ihn.
struct RingingView: View {
    @EnvironmentObject private var state: AppState
    let session: RingingSession
    @ObservedObject private var model: WakeFlowModel
    @ObservedObject private var audio: AlarmAudioService

    init(session: RingingSession, audio: AlarmAudioService) {
        self.session = session
        model = session.model
        self.audio = audio
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x0A0E1A), Color(hex: 0x120F1C)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            switch model.stage {
            case .missions:
                missionLayout
            case .verification:
                VerificationView(model: model)
            case .done(let outcome):
                WakeCompleteView(model: model, outcome: outcome)
            }
        }
        .statusBarHidden()
        .onAppear {
            model.start()
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            model.stop()
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    private var missionLayout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(WachFormat.time(session.key.occurrence))
                    .font(.system(size: 48, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color.wachPrimary)
                Text(tr("Aufstehen!", "Get up!"))
                    .font(.system(.largeTitle, weight: .heavy))
                    .foregroundStyle(Color.wachText)
                Text(tr("Löse die Aufgabe, um den Alarm zu beenden.", "Complete the task to end the alarm."))
                    .font(WachFont.body)
                    .foregroundStyle(Color.wachTextSecondary)
                    .padding(.top, 4)

                HStack {
                    Text(tr("Mission \(model.missionNumber) von \(model.missions.count)",
                            "Mission \(model.missionNumber) of \(model.missions.count)"))
                    Text("·")
                    Label(model.currentMission.title, systemImage: model.currentMission.symbol)
                    Spacer()
                    Text(WachFormat.countdown(model.remaining))
                        .monospacedDigit()
                        .accessibilityLabel(tr("Noch \(Int(model.remaining)) Sekunden", "\(Int(model.remaining)) seconds left"))
                }
                .font(WachFont.caption.weight(.bold))
                .foregroundStyle(Color.wachTextSecondary)
                .padding(.top, 18)
                WachProgressBar(progress: model.remaining / max(model.flow.timeLimit, 1))
                    .padding(.top, 8)

                missionContent
                    .id(model.missionRun)
                    .padding(.top, 20)

                if let feedback = model.feedback {
                    Text(feedback.text)
                        .font(WachFont.caption)
                        .foregroundStyle(feedback.isError ? Color.wachError : Color.wachSuccess)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                        .padding(.top, 12)
                        .accessibilityIdentifier("missionFeedback")
                        .onAppear { UIAccessibility.post(notification: .announcement, argument: feedback.text) }
                }

                if !model.useAlternative && hasAlternative {
                    Button(tr("Barrierefreie Alternative", "Accessible alternative")) { model.switchToAlternative() }
                        .font(WachFont.caption.weight(.semibold))
                        .foregroundStyle(Color.wachTextSecondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.top, 8)
                }

                if session.alarm.partnerMode != .off {
                    Text(tr("Partner-Modus aktiv · \(audio.route.title)", "Partner mode on · \(audio.route.title)"))
                        .font(WachFont.caption)
                        .foregroundStyle(Color.wachPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }

                EmergencyExitButton { model.emergencyExit() }
                    .padding(.top, 16)
            }
            .padding(.horizontal, WachSpacing.screenHorizontal)
            .padding(.vertical, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var hasAlternative: Bool {
        switch model.currentMission {
        case .math, .shake, .memory, .steps, .light: return true
        case .photo, .toothbrush, .code: return true
        }
    }

    @ViewBuilder
    private var missionContent: some View {
        switch model.currentMission {
        case .math:
            MathMissionView(model: model)
        case .shake:
            ShakeMissionView(model: model)
        case .memory:
            MemoryMissionView(model: model)
        case .steps:
            StepsMissionView(model: model)
        case .photo:
            if model.useAlternative { MathMissionView(model: model) } else {
                PhotoMissionView(model: model, task: [PhotoTask.somethingGreen, .light, .toothbrush][model.missionRun % 3 == 0 ? 0 : (session.key.occurrence.hashValue & 1)])
            }
        case .toothbrush:
            if model.useAlternative { MathMissionView(model: model) } else { PhotoMissionView(model: model, task: .toothbrush) }
        case .light:
            PhotoMissionView(model: model, task: .light)
        case .code:
            if model.useAlternative || state.settings.wakeCode == nil {
                MathMissionView(model: model)
            } else {
                CodeMissionView(model: model, code: state.settings.wakeCode ?? "")
            }
        }
    }
}

// MARK: - Wach-Bestätigung

struct VerificationView: View {
    @ObservedObject var model: WakeFlowModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch model.verification?.phase {
            case .waiting?:
                Text(tr("Geschafft. \(WachFormat.time(Date())).", "Done. \(WachFormat.time(Date())).").replacingOccurrences(of: "..", with: "."))
                    .font(.system(.largeTitle, weight: .heavy))
                    .foregroundStyle(Color.wachText)
                Text(tr("Bleib 5 Minuten wach. Wir prüfen es.", "Stay awake for 5 minutes. We'll check."))
                    .font(WachFont.body)
                    .foregroundStyle(Color.wachTextSecondary)
                Spacer()
                Text(WachFormat.countdown(model.verification?.remaining(at: model.now) ?? 0))
                    .font(.system(size: 96, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color.wachPrimary)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(tr("Noch \(WachFormat.duration(model.verification?.remaining(at: model.now) ?? 0))",
                                           "\(WachFormat.duration(model.verification?.remaining(at: model.now) ?? 0)) left"))
                Text(tr("Danach: Geh in die Küche und tippe auf „Ich bin wach“.",
                        "Then: go to the kitchen and tap “I'm awake”."))
                    .font(WachFont.body)
                    .foregroundStyle(Color.wachText)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                Spacer()
            case .confirm?:
                Text(tr("Zeit für den Check.", "Time for the check."))
                    .font(.system(.largeTitle, weight: .heavy))
                    .foregroundStyle(Color.wachText)
                Text(tr("Geh in die Küche und tippe auf „Ich bin wach“.", "Go to the kitchen and tap “I'm awake”."))
                    .font(WachFont.body)
                    .foregroundStyle(Color.wachTextSecondary)
                Spacer()
                bigButton
                Text(tr("Noch \(WachFormat.countdown(model.verification?.remaining(at: model.now) ?? 0))",
                        "\(WachFormat.countdown(model.verification?.remaining(at: model.now) ?? 0)) left"))
                    .font(WachFont.caption)
                    .foregroundStyle(Color.wachTextSecondary)
                    .frame(maxWidth: .infinity)
                Spacer()
            case .ringing?:
                Text(tr("Bist du noch wach?", "Are you still awake?"))
                    .font(.system(.largeTitle, weight: .heavy))
                    .foregroundStyle(Color.wachText)
                Text(tr("Du hast den Check verpasst. Tippe auf „Ich bin wach“. In 5 Minuten prüfen wir noch einmal.",
                        "You missed the check. Tap “I'm awake”. We'll check again in 5 minutes."))
                    .font(WachFont.body)
                    .foregroundStyle(Color.wachTextSecondary)
                Spacer()
                bigButton
                Spacer()
            case .verified?, nil:
                EmptyView()
            }

            EmergencyExitButton { model.emergencyExit() }
        }
        .padding(.horizontal, WachSpacing.screenHorizontal)
        .padding(.vertical, 24)
    }

    private var bigButton: some View {
        Button(action: model.confirmAwake) {
            VStack(spacing: 10) {
                Image(systemName: "sun.max.fill").font(.system(size: 48, weight: .bold))
                Text(tr("Ich bin wach", "I'm awake")).font(.system(.title, weight: .bold))
            }
            .frame(maxWidth: .infinity, minHeight: 220)
            .foregroundStyle(Color.wachOnPrimary)
            .background(RoundedRectangle(cornerRadius: 36).fill(Color.wachPrimary))
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("confirmAwake")
    }
}

// MARK: - Abschluss

struct WakeCompleteView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject var model: WakeFlowModel
    let outcome: WakeFlowModel.Outcome
    @State private var showRoutine = false
    @State private var feedbackGiven = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Image(systemName: "sun.max.fill")
                .font(.system(size: 56, weight: .bold))
                .foregroundStyle(Color.wachPrimary)
            Text(outcome.verified
                 ? tr("Du bist wach. \(WachFormat.time(outcome.finishedAt)).", "You're awake. \(WachFormat.time(outcome.finishedAt)).")
                 : tr("Geschafft. \(WachFormat.time(outcome.finishedAt)).", "Done. \(WachFormat.time(outcome.finishedAt))."))
                .font(.system(.largeTitle, weight: .heavy))
                .foregroundStyle(Color.wachText)
                .accessibilityIdentifier("wakeComplete")
            if let text = comparisonText {
                Text(text).font(WachFont.body).foregroundStyle(Color.wachTextSecondary)
            }

            if !feedbackGiven && !model.missions.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("Wie war die Mission?", "How was the mission?")).overlineStyle()
                    HStack(spacing: 8) {
                        feedbackButton(tr("Zu leicht", "Too easy"), .tooEasy)
                        feedbackButton(tr("Genau richtig", "Just right"), .justRight)
                        feedbackButton(tr("Zu schwer", "Too hard"), .tooHard)
                    }
                }
                .padding(.top, 12)
            }
            Spacer()
            if state.access.routineAvailable {
                PrimaryButton(title: tr("Morgenroutine starten", "Start morning routine"), systemImage: "checklist") {
                    showRoutine = true
                }
                SecondaryButton(title: tr("Zur Übersicht", "Go to overview")) { Task { await state.closeWake() } }
            } else {
                PrimaryButton(title: tr("Zur Übersicht", "Go to overview")) { Task { await state.closeWake() } }
            }
        }
        .padding(.horizontal, WachSpacing.screenHorizontal)
        .padding(.vertical, 24)
        .sheet(isPresented: $showRoutine) {
            NavigationStack {
                ZStack {
                    WachBackground()
                    ScrollView { RoutineCard().padding(WachSpacing.screenHorizontal) }
                }
                .navigationTitle(tr("Morgenroutine", "Morning routine"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(tr("Fertig", "Done")) {
                            showRoutine = false
                            Task { await state.closeWake() }
                        }
                    }
                }
            }
        }
    }

    private func feedbackButton(_ title: String, _ feedback: MissionEngine.Feedback) -> some View {
        Button {
            state.updateMissions { list in
                for type in Set(model.missions) {
                    if let i = list.firstIndex(where: { $0.type == type }) { MissionEngine.apply(feedback, to: &list[i]) }
                }
            }
            feedbackGiven = true
        } label: {
            Text(title)
                .font(WachFont.caption.weight(.bold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(Color.wachText)
                .background(Capsule().fill(Color.wachCardLight))
        }
        .buttonStyle(PressableStyle())
    }

    private var comparisonText: String? {
        switch outcome.comparison {
        case .faster(let m, let yesterday)?:
            return yesterday
                ? tr("\(WachFormat.minutes(m)) schneller als gestern.", "\(WachFormat.minutes(m)) faster than yesterday.")
                : tr("\(WachFormat.minutes(m)) schneller als beim letzten Mal.", "\(WachFormat.minutes(m)) faster than last time.")
        case .slower(let m, let yesterday)?:
            return yesterday
                ? tr("Gestern warst du \(WachFormat.minutes(m)) schneller.", "Yesterday you were \(WachFormat.minutes(m)) faster.")
                : tr("Beim letzten Mal warst du \(WachFormat.minutes(m)) schneller.", "Last time you were \(WachFormat.minutes(m)) faster.")
        case .same(let yesterday)?:
            return yesterday ? tr("Genauso schnell wie gestern.", "Just as fast as yesterday.")
                             : tr("Genauso schnell wie beim letzten Mal.", "Just as fast as last time.")
        case nil:
            return nil
        }
    }
}

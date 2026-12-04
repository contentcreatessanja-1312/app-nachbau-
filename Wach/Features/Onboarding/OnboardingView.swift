import SwiftUI
import WachCore

/// Onboarding in 7 Schritten (Spec 5.1). Ziel: in 2 Minuten ein echter Test-Alarm.
struct OnboardingView: View {
    @EnvironmentObject private var state: AppState
    @State private var step = 0
    @State private var wakeTime = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    @State private var testDate: Date?
    @State private var testError: String?
    @State private var partnerMode: PartnerMode = .off
    @State private var saving = false

    private let count = 7

    var body: some View {
        ZStack {
            WachBackground()
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    ForEach(0..<count, id: \.self) { i in
                        Capsule()
                            .fill(i <= step ? Color.wachPrimary : Color.wachDivider)
                            .frame(height: 4)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel(tr("Schritt \(step + 1) von \(count)", "Step \(step + 1) of \(count)"))
                .padding(.top, 12)

                ScrollView {
                    content
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 32)
                }
                .scrollBounceBehavior(.basedOnSize)

                footer
            }
            .padding(.horizontal, WachSpacing.screenHorizontal)
            .padding(.bottom, 12)
        }
        .onAppear { Analytics.shared.track(.onboardingStarted) }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case 0:
            page(symbol: "sun.max.fill",
                 title: tr("Wach!", "Wach!"),
                 text: tr("Der Wecker, der erst aufhört, wenn du wirklich aufgestanden bist.",
                          "The alarm that only stops once you have actually got up."))
        case 1:
            page(symbol: "zzz",
                 title: tr("Snooze ist der Feind.", "Snooze is the enemy."),
                 text: tr("Ausschalten im Halbschlaf ist zu leicht. Wach! macht es dir schwer: Erst eine kurze Aufgabe, dann ist Ruhe.",
                          "Turning off an alarm half-asleep is too easy. Wach! makes it harder: a short task first, then it's quiet."))
        case 2:
            VStack(alignment: .leading, spacing: 20) {
                Text(tr("So funktioniert’s", "How it works"))
                    .font(WachFont.title).foregroundStyle(Color.wachText)
                bullet("brain.head.profile", tr("Missionen", "Missions"),
                       tr("Rechnen, Schütteln, Memory, Foto und mehr. Wach! passt die Schwierigkeit an.",
                          "Math, shaking, memory, photo and more. Wach! adapts the difficulty."))
                bullet("alarm.waves.left.and.right", tr("Backup-Alarme", "Backup alarms"),
                       tr("Klingelt nach 5 und 10 Minuten erneut, falls du nicht reagierst.",
                          "Rings again after 5 and 10 minutes if you don't respond."))
                bullet("checkmark.seal.fill", tr("Wach-Bestätigung", "Awake check"),
                       tr("5 Minuten später fragen wir nach. Wieder eingeschlafen? Dann klingelt es.",
                          "We check again 5 minutes later. Fell back asleep? Then it rings."))
            }
        case 3:
            VStack(alignment: .leading, spacing: 20) {
                Text(tr("Wann willst du aufstehen?", "When do you want to get up?"))
                    .font(WachFont.title).foregroundStyle(Color.wachText)
                DatePicker("", selection: $wakeTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                HStack(spacing: 6) {
                    ForEach(WachFormat.weekdayOrder, id: \.self) { day in
                        Button {
                            if weekdays.contains(day) { weekdays.remove(day) } else { weekdays.insert(day) }
                        } label: {
                            Text(WachFormat.weekdayShort(day))
                                .font(WachFont.caption.weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .foregroundStyle(weekdays.contains(day) ? Color.wachOnPrimary : Color.wachText)
                                .background(Circle().fill(weekdays.contains(day) ? Color.wachPrimary : Color.wachCardLight))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(WachFormat.weekdayName(day))
                        .accessibilityAddTraits(weekdays.contains(day) ? .isSelected : [])
                    }
                }
                Text(WachFormat.repeatSummary(Alarm(time: wakeTime, weekdays: weekdays)))
                    .font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
            }
        case 4:
            page(symbol: "bell.badge.fill",
                 title: tr("Damit der Alarm sicher klingelt", "So the alarm rings reliably"),
                 text: tr("Wach! braucht Mitteilungen und – ab iOS 26 – die Erlaubnis für „Wecker & Timer“. Dann klingelt es auch im Stummmodus und im Fokus.",
                          "Wach! needs notifications and, on iOS 26 and later, permission for “Alarms & Timers”. Then it rings even when muted or in Focus."))
        case 5:
            VStack(alignment: .leading, spacing: 16) {
                Text(tr("Der 2-Minuten-Test", "The 2-minute test"))
                    .font(WachFont.title).foregroundStyle(Color.wachText)
                Text(tr("Wir lassen jetzt einen echten Alarm klingeln. So weißt du heute schon, dass er morgen funktioniert.",
                        "We'll ring a real alarm now. That way you know today that it will work tomorrow."))
                    .font(WachFont.body).foregroundStyle(Color.wachTextSecondary)
                if let testDate {
                    WachCard {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(tr("TEST-ALARM", "TEST ALARM")).overlineStyle()
                                Text(testDate > context.date ? WachFormat.countdown(testDate.timeIntervalSince(context.date)) : tr("Klingelt …", "Ringing …"))
                                    .font(.system(size: 48, weight: .bold).monospacedDigit())
                                    .foregroundStyle(Color.wachPrimary)
                                Text(tr("Lass die App ruhig offen oder sperre dein iPhone.", "Keep the app open or lock your iPhone."))
                                    .font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
                            }
                        }
                    }
                }
                if let testError {
                    Text(testError).font(WachFont.caption).foregroundStyle(Color.wachError)
                }
            }
        default:
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundStyle(Color.wachPrimary)
                Text(tr("Alles bereit.", "All set."))
                    .font(WachFont.title).foregroundStyle(Color.wachText)
                Text(tr("Dein Alarm um \(WachFormat.time(wakeTime)) steht. Schläft jemand neben dir? Wähle den Partner-Modus.",
                        "Your alarm at \(WachFormat.time(wakeTime)) is set. Someone sleeping next to you? Choose partner mode."))
                    .font(WachFont.body).foregroundStyle(Color.wachTextSecondary)
                Picker(tr("Partner-Modus", "Partner mode"), selection: $partnerMode) {
                    ForEach(PartnerMode.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Text(partnerMode.hint).font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 8) {
            switch step {
            case 4:
                PrimaryButton(title: tr("Erlauben", "Allow"), systemImage: "checkmark") {
                    Task {
                        await state.requestPermissions()
                        next()
                    }
                }
            case 5:
                if testDate == nil {
                    PrimaryButton(title: tr("Test-Alarm in 30 Sekunden", "Test alarm in 30 seconds"), systemImage: "alarm") {
                        Task { await startTest() }
                    }
                    SecondaryButton(title: tr("Später testen", "Test later")) { next() }
                } else {
                    PrimaryButton(title: tr("Weiter", "Continue")) { next() }
                }
            case count - 1:
                PrimaryButton(title: tr("Los geht’s", "Let's go"), isEnabled: !saving) {
                    Task { await finish() }
                }
            default:
                PrimaryButton(title: tr("Weiter", "Continue")) { next() }
            }
        }
        .padding(.top, 12)
    }

    private func page(symbol: String, title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            Image(systemName: symbol).font(.system(size: 56, weight: .bold)).foregroundStyle(Color.wachPrimary)
                .accessibilityHidden(true)
            Text(title).font(WachFont.title).foregroundStyle(Color.wachText)
            Text(text).font(WachFont.body).foregroundStyle(Color.wachTextSecondary)
        }
    }

    private func bullet(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol).font(.system(size: 22, weight: .semibold)).foregroundStyle(Color.wachPrimary)
                .frame(width: 32).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(WachFont.bodyStrong).foregroundStyle(Color.wachText)
                Text(text).font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func next() {
        withAnimation(.easeInOut(duration: 0.25)) { step = min(step + 1, count - 1) }
    }

    private func startTest() async {
        do {
            testDate = try await state.createTestAlarm(in: 30)
            testError = nil
        } catch {
            testError = error.localizedDescription
        }
    }

    private func finish() async {
        saving = true
        var alarm = state.newAlarmTemplate(time: wakeTime)
        alarm.weekdays = weekdays
        alarm.partnerMode = partnerMode
        do {
            try await state.save(alarm)
            state.finishOnboarding()
        } catch {
            testError = error.localizedDescription
            step = 3
        }
        saving = false
    }
}

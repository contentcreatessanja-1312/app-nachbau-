import AVFoundation
import SwiftUI
import WachCore

struct AlarmEditorView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    private let original: Alarm?
    @State private var draft: Alarm
    @State private var timeOfDay: Date
    @State private var preset: RepeatPreset
    @State private var errorMessage: String?
    @State private var isSaving = false
    @State private var confirmDelete = false
    @State private var appliedDefaults = false
    @StateObject private var preview = SoundPreviewPlayer()

    init(alarm: Alarm?) {
        original = alarm
        let base = alarm ?? Alarm(time: AlarmEditorView.defaultTime(), weekdays: RepeatPreset.workdays)
        _draft = State(initialValue: base)
        _timeOfDay = State(initialValue: base.time)
        _preset = State(initialValue: RepeatPreset(weekdays: base.weekdays))
    }

    var body: some View {
        content
            .onAppear {
                guard original == nil, !appliedDefaults else { return }
                appliedDefaults = true
                var template = state.newAlarmTemplate(time: draft.time)
                template.weekdays = draft.weekdays
                draft = template
            }
    }

    private var content: some View {
        NavigationStack {
            ZStack {
                WachBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        timeSection
                        repeatSection
                        labelSection
                        soundSection
                        wakeLevelSection
                        missionSection
                        partnerSection
                        backupSection
                        messages
                        if original != nil { deleteButton }
                    }
                    .padding(.horizontal, WachSpacing.screenHorizontal)
                    .padding(.vertical, 16)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(original == nil ? "Neuer Alarm" : "Alarm bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                PrimaryButton(title: "Alarm speichern", isEnabled: !isSaving) { save() }
                    .padding(.horizontal, WachSpacing.screenHorizontal)
                    .padding(.vertical, 8)
                    .background(Color.wachBackgroundDeep.opacity(0.95).ignoresSafeArea())
            }
            .onDisappear { preview.stop() }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: Abschnitte

    private var timeSection: some View {
        DatePicker("Weckzeit", selection: $timeOfDay, displayedComponents: .hourAndMinute)
            .datePickerStyle(.wheel)
            .labelsHidden()
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: WachSpacing.cardRadius).fill(Color.wachCard))
    }

    private var repeatSection: some View {
        section("Wiederholung") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(RepeatPreset.allCases, id: \.self) { option in
                        Button {
                            preset = option
                            if let days = option.weekdays { draft.weekdays = days }
                        } label: {
                            Chip(text: option.title, isHighlighted: preset == option)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(preset == option ? .isSelected : [])
                    }
                }
            }
            if preset != .once {
                HStack(spacing: 6) {
                    ForEach(WachFormat.weekdayOrder, id: \.self) { day in
                        let isOn = draft.weekdays.contains(day)
                        Button {
                            if isOn { draft.weekdays.remove(day) } else { draft.weekdays.insert(day) }
                            preset = RepeatPreset(weekdays: draft.weekdays)
                            if draft.weekdays.isEmpty { preset = .custom }
                        } label: {
                            Text(WachFormat.weekdayShort(day))
                                .font(WachFont.caption.weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .foregroundStyle(isOn ? Color.wachOnPrimary : Color.wachText)
                                .background(Circle().fill(isOn ? Color.wachPrimary : Color.wachCardLight))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
            } else {
                Text("Klingelt einmal: \(WachFormat.day(oneOffDate)), \(WachFormat.time(oneOffDate)).")
                    .font(WachFont.caption)
                    .foregroundStyle(Color.wachTextSecondary)
            }
        }
    }

    private var labelSection: some View {
        section("Bezeichnung") {
            TextField("z. B. Arbeit", text: $draft.label)
                .textInputAutocapitalization(.sentences)
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.wachCard))
                .onChange(of: draft.label) { _, value in
                    if value.count > Alarm.maxLabelLength {
                        draft.label = String(value.prefix(Alarm.maxLabelLength))
                    }
                }
            Text("\(draft.label.count) / \(Alarm.maxLabelLength)")
                .font(WachFont.caption)
                .foregroundStyle(Color.wachTextSecondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var soundSection: some View {
        section("Ton") {
            VStack(spacing: 8) {
                ForEach(AlarmSound.all) { sound in
                    let selected = draft.soundName == sound.id
                    HStack(spacing: 12) {
                        Button {
                            draft.soundName = sound.id
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selected ? Color.wachPrimary : Color.wachTextSecondary)
                                    .font(.title3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sound.name).font(WachFont.bodyStrong).foregroundStyle(Color.wachText)
                                    Text(sound.description).font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
                                }
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])

                        Button {
                            preview.toggle(sound)
                        } label: {
                            Image(systemName: preview.playing == sound.id ? "stop.fill" : "play.fill")
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(Color.wachCardLight))
                                .foregroundStyle(Color.wachText)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(preview.playing == sound.id ? "Vorschau stoppen" : "Vorschau \(sound.name)")
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.wachCard))
                }
            }
        }
    }

    private var wakeLevelSection: some View {
        section("Weckstufe") {
            Picker("Weckstufe", selection: $draft.wakeLevel) {
                ForEach(WakeLevel.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(draft.wakeLevel.subtitle)
                .font(WachFont.caption)
                .foregroundStyle(Color.wachTextSecondary)
        }
    }

    private var missionSection: some View {
        section(tr("Missionen", "Missions")) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                ForEach(MissionCatalog.types, id: \.self) { type in
                    let allowed = state.access.allowedMissions.contains(type)
                    let selected = draft.missionIDs.contains(type.builtInID)
                    Button {
                        guard allowed else { state.showPaywall = true; return }
                        if selected {
                            draft.missionIDs.removeAll { $0 == type.builtInID }
                        } else {
                            draft.missionIDs.append(type.builtInID)
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: allowed ? type.symbol : "lock.fill")
                            Text(type.title).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer(minLength: 0)
                        }
                        .font(WachFont.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .foregroundStyle(selected ? Color.wachOnPrimary : (allowed ? Color.wachText : Color.wachTextSecondary))
                        .background(RoundedRectangle(cornerRadius: 14).fill(selected ? Color.wachPrimary : Color.wachCardLight))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityHint(allowed ? "" : tr("Teil von Wach! Plus", "Part of Wach! Plus"))
                }
            }
            Text(tr("Wach! wählt morgens \(draft.wakeLevel.missionCount) davon aus.",
                    "Each morning Wach! picks \(draft.wakeLevel.missionCount) of these."))
                .font(WachFont.caption)
                .foregroundStyle(Color.wachTextSecondary)
        }
    }

    private var partnerSection: some View {
        section(tr("Partner-Modus", "Partner mode")) {
            Picker(tr("Partner-Modus", "Partner mode"), selection: $draft.partnerMode) {
                ForEach(PartnerMode.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .disabled(!state.access.partnerModeAvailable)
            Text(state.access.partnerModeAvailable ? draft.partnerMode.hint : tr("Teil von Wach! Plus.", "Part of Wach! Plus."))
                .font(WachFont.caption)
                .foregroundStyle(Color.wachTextSecondary)
        }
    }

    private var backupSection: some View {
        WachCard {
            VStack(spacing: 16) {
                ToggleRow(title: tr("Sanftes Aufwachen", "Gentle wake"),
                          subtitle: tr("Leiser Ton 30 Minuten vorher, danach steigt der Alarm langsam an.", "Quiet tone 30 minutes before, then the alarm slowly gets louder."),
                          isOn: $draft.gentleWakeEnabled)
                Divider().overlay(Color.wachCardLight)
                ToggleRow(title: tr("Backup-Alarm", "Backup alarm"),
                          subtitle: tr("Klingelt nach 5 und nach 10 Minuten erneut, bis du wirklich wach bist.", "Rings again after 5 and 10 minutes until you're really awake."),
                          isOn: $draft.backupEnabled)
            }
        }
    }

    @ViewBuilder
    private var messages: some View {
        let validation = AlarmValidation.validate(candidate, now: Date(), planner: AlarmPlanner())
        if let sleep = validation.shortSleep {
            Label("Nur \(WachFormat.duration(sleep)) bis zum Alarm. Der Alarm klingelt trotzdem.",
                  systemImage: "moon.zzz.fill")
                .font(WachFont.caption)
                .foregroundStyle(Color.wachWarning)
        }
        if let errorMessage {
            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                .font(WachFont.caption)
                .foregroundStyle(Color.wachError)
        }
    }

    private var deleteButton: some View {
        SecondaryButton(title: "Alarm löschen", systemImage: "trash", tint: .wachError) {
            confirmDelete = true
        }
        .confirmationDialog("Alarm wirklich löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                guard let original else { return }
                Task {
                    await state.delete(id: original.id)
                    dismiss()
                }
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).overlineStyle()
            content()
        }
    }

    // MARK: Logik

    /// Bei „Einmal“: heute zur gewählten Uhrzeit, oder morgen, wenn die Uhrzeit schon vorbei ist.
    private var oneOffDate: Date {
        let calendar = Calendar.current
        let hm = calendar.dateComponents([.hour, .minute], from: timeOfDay)
        let today = calendar.date(bySettingHour: hm.hour ?? 0, minute: hm.minute ?? 0, second: 0, of: Date()) ?? timeOfDay
        return today > Date() ? today : (calendar.date(byAdding: .day, value: 1, to: today) ?? today)
    }

    /// Der Alarm, wie er gespeichert würde.
    private var candidate: Alarm {
        var alarm = draft
        alarm.isEnabled = true
        if preset == .once || alarm.weekdays.isEmpty {
            alarm.weekdays = []
            alarm.time = oneOffDate
        } else {
            let hm = Calendar.current.dateComponents([.hour, .minute], from: timeOfDay)
            alarm.time = Calendar.current.date(bySettingHour: hm.hour ?? 0, minute: hm.minute ?? 0, second: 0,
                                               of: Date()) ?? timeOfDay
        }
        alarm.label = alarm.label.trimmingCharacters(in: .whitespacesAndNewlines)
        return alarm
    }

    private func save() {
        let alarm = candidate
        let validation = AlarmValidation.validate(alarm, now: Date(), planner: AlarmPlanner())
        guard validation.isValid else {
            errorMessage = validation.issues.map(Self.message).joined(separator: "\n")
            return
        }
        preview.stop()
        isSaving = true
        Task {
            do {
                try await state.save(alarm)
                dismiss()
            } catch {
                errorMessage = "Speichern fehlgeschlagen: \(error.localizedDescription)"
            }
            isSaving = false
        }
    }

    private static func message(_ issue: AlarmIssue) -> String {
        switch issue {
        case .missingMission: return tr("Wähle mindestens eine Mission.", "Choose at least one mission.")
        case .missingSound: return "Wähle einen Ton."
        case .oneOffInPast: return "Die Weckzeit muss in der Zukunft liegen."
        case .labelTooLong: return "Die Bezeichnung darf höchstens \(Alarm.maxLabelLength) Zeichen haben."
        }
    }

    private static func defaultTime() -> Date {
        Calendar.current.date(bySettingHour: 6, minute: 30, second: 0, of: Date()) ?? Date()
    }
}

/// 5-Sekunden-Vorschau eines Weck-Tons.
@MainActor
final class SoundPreviewPlayer: ObservableObject {
    @Published private(set) var playing: String?
    private var player: AVAudioPlayer?
    private var stopTask: Task<Void, Never>?

    func toggle(_ sound: AlarmSound) {
        if playing == sound.id { stop(); return }
        stop()
        guard let url = sound.url, let player = try? AVAudioPlayer(contentsOf: url) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        player.volume = 0.8
        player.play()
        self.player = player
        playing = sound.id
        stopTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            self?.stop()
        }
    }

    func stop() {
        stopTask?.cancel()
        stopTask = nil
        player?.stop()
        player = nil
        playing = nil
    }
}

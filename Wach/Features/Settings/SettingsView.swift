import SwiftUI
import UIKit
import WachCore

/// Einstellungen (Spec 5.11).
struct SettingsView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject var purchases: PurchaseManager
    @State private var defaults = SettingsStore.AlarmDefaults()
    @State private var analytics = Analytics.shared.isOptedIn
    @State private var confirmReset = false
    @State private var showCheck = false
    @State private var editingCode = false

    var body: some View {
        NavigationStack {
            Form {
                Section(tr("Alarme", "Alarms")) {
                    Picker(tr("Standard-Weckstufe", "Default wake level"), selection: $defaults.wakeLevel) {
                        ForEach(WakeLevel.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Toggle(tr("Backup-Alarme (+5 und +10 Min.)", "Backup alarms (+5 and +10 min)"), isOn: $defaults.backupEnabled)
                    Toggle(tr("Sanftes Aufwachen", "Gentle wake"), isOn: $defaults.gentleWakeEnabled)
                    Button(tr("Alarm-Check öffnen", "Open alarm check")) { showCheck = true }
                }

                Section {
                    NavigationLink(tr("Missionen", "Missions")) { MissionSettingsView() }
                    NavigationLink(tr("Wach-Code", "Wake code")) { WakeCodeView() }
                } header: {
                    Text(tr("Missionen", "Missions"))
                } footer: {
                    Text(tr("Mindestens \(MissionEngine.minimumActive) Missionen bleiben aktiv.",
                            "At least \(MissionEngine.minimumActive) missions stay enabled."))
                }

                Section(tr("Töne", "Sounds")) {
                    Picker(tr("Standard-Ton", "Default sound"), selection: $defaults.soundName) {
                        ForEach(AlarmSound.all) { Text($0.name).tag($0.id) }
                    }
                }

                Section {
                    Picker(tr("Partner-Modus", "Partner mode"), selection: $defaults.partnerMode) {
                        ForEach(PartnerMode.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .disabled(!state.access.partnerModeAvailable)
                } header: {
                    Text(tr("Partner-Modus", "Partner mode"))
                } footer: {
                    Text(state.access.partnerModeAvailable ? defaults.partnerMode.hint
                         : tr("Teil von Wach! Plus.", "Part of Wach! Plus."))
                }

                Section {
                    Toggle(tr("Wach-Bestätigung nach 5 Minuten", "Awake check after 5 minutes"), isOn: $defaults.verificationEnabled)
                        .disabled(!state.access.verificationAvailable)
                } header: {
                    Text(tr("Wach-Bestätigung", "Awake check"))
                } footer: {
                    Text(tr("Nach der Mission prüft Wach!, ob du wach geblieben bist. Wenn nicht, klingelt es erneut.",
                            "After the mission Wach! checks that you stayed awake. If not, it rings again."))
                }

                Section(tr("Benachrichtigungen", "Notifications")) {
                    Button(tr("Berechtigungen anfragen", "Request permissions")) { Task { await state.requestPermissions() } }
                    Button(tr("iOS-Einstellungen öffnen", "Open iOS Settings")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }

                Section {
                    Toggle(tr("Anonyme Nutzungsstatistik", "Anonymous usage statistics"), isOn: $analytics)
                    NavigationLink(tr("Datenschutz", "Privacy")) { PrivacyView() }
                } header: {
                    Text(tr("Datenschutz", "Privacy"))
                } footer: {
                    Text(tr("Standardmäßig aus. Wird nur auf diesem Gerät gezählt.", "Off by default. Only counted on this device."))
                }

                Section(tr("Abo", "Subscription")) {
                    HStack {
                        Text("Wach! Plus")
                        Spacer()
                        Text(purchases.isPremium ? tr("Aktiv", "Active")
                             : state.access.hasFullAccess ? tr("Kennenlernphase", "Intro period") : tr("Kostenlos", "Free"))
                            .foregroundStyle(Color.wachTextSecondary)
                    }
                    if !purchases.isPremium {
                        Button(tr("Wach! Plus ansehen", "See Wach! Plus")) { state.showPaywall = true }
                    }
                    Button(tr("Käufe wiederherstellen", "Restore purchases")) { Task { await purchases.restore() } }
                    Link(tr("Abo verwalten", "Manage subscription"), destination: AppLinks.subscriptions)
                    if let message = purchases.message {
                        Text(message).font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
                    }
                }

                Section(tr("Über", "About")) {
                    HStack {
                        Text(tr("Version", "Version"))
                        Spacer()
                        Text(SettingsStore.currentAppVersion).foregroundStyle(Color.wachTextSecondary)
                    }
                    Link(tr("Nutzungsbedingungen (Apple EULA)", "Terms of use (Apple EULA)"), destination: AppLinks.terms)
                }

                Section {
                    Button(tr("App zurücksetzen", "Reset app"), role: .destructive) { confirmReset = true }
                } footer: {
                    Text(tr("Löscht alle Alarme, Ergebnisse und Einstellungen auf diesem Gerät. Käufe bleiben erhalten.",
                            "Deletes all alarms, results and settings on this device. Purchases are kept."))
                }
            }
            .scrollContentBackground(.hidden)
            .background(WachBackground())
            .navigationTitle(tr("Einstellungen", "Settings"))
            .onAppear { defaults = state.settings.alarmDefaults }
            .onChange(of: defaults) { _, value in
                state.settings.alarmDefaults = value
                Analytics.shared.track(.settingsChanged)
            }
            .onChange(of: analytics) { _, value in Analytics.shared.isOptedIn = value }
            .confirmationDialog(tr("Wirklich alles löschen?", "Really delete everything?"), isPresented: $confirmReset,
                                titleVisibility: .visible) {
                Button(tr("App zurücksetzen", "Reset app"), role: .destructive) { Task { await state.resetApp() } }
            }
            .sheet(isPresented: $showCheck) { AlarmCheckView() }
        }
    }
}

/// Missionen ein- und ausschalten (min. 3 aktiv), Premium-Missionen gesperrt anzeigen.
struct MissionSettingsView: View {
    @EnvironmentObject private var state: AppState
    @State private var hint: String?

    var body: some View {
        Form {
            Section {
                ForEach(state.settings.missions) { mission in
                    let allowed = state.access.allowedMissions.contains(mission.type)
                    HStack(spacing: 12) {
                        Image(systemName: mission.type.symbol).frame(width: 28).foregroundStyle(Color.wachPrimary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mission.type.title)
                            Text(allowed ? mission.type.subtitle : tr("Wach! Plus", "Wach! Plus"))
                                .font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
                        }
                        Spacer()
                        if allowed {
                            Toggle("", isOn: binding(for: mission.type)).labelsHidden()
                        } else {
                            Button { state.showPaywall = true } label: { Image(systemName: "lock.fill") }
                                .accessibilityLabel(tr("Freischalten", "Unlock"))
                        }
                    }
                    .frame(minHeight: 44)
                }
            } footer: {
                Text(hint ?? tr("Wach! wählt morgens zufällig aus deinen aktiven Missionen und lernt, welche dir liegen.",
                                "Each morning Wach! picks from your active missions and learns which ones suit you."))
            }
        }
        .scrollContentBackground(.hidden)
        .background(WachBackground())
        .navigationTitle(tr("Missionen", "Missions"))
    }

    private func binding(for type: MissionType) -> Binding<Bool> {
        Binding(
            get: { state.settings.missions.first { $0.type == type }?.isEnabled ?? false },
            set: { on in
                if !on && !MissionEngine.canDisable(type, in: state.settings.missions) {
                    hint = tr("Mindestens \(MissionEngine.minimumActive) Missionen müssen aktiv bleiben.",
                              "At least \(MissionEngine.minimumActive) missions must stay enabled.")
                    return
                }
                if type == .code && on && state.settings.wakeCode == nil {
                    hint = tr("Lege zuerst einen Wach-Code fest.", "Set a wake code first.")
                    return
                }
                hint = nil
                state.updateMissions { list in
                    if let i = list.firstIndex(where: { $0.type == type }) { list[i].isEnabled = on }
                }
            }
        )
    }
}

/// Wach-Code: 4 Ziffern, z. B. auf einem Zettel in der Küche.
struct WakeCodeView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""

    var body: some View {
        Form {
            Section {
                SecureField(tr("4 Ziffern", "4 digits"), text: $code)
                    .keyboardType(.numberPad)
                    .onChange(of: code) { _, value in code = String(value.filter(\.isNumber).prefix(4)) }
                Button(tr("Speichern", "Save")) {
                    state.settings.wakeCode = code
                    state.objectWillChange.send()
                    dismiss()
                }
                .disabled(!WakeCode.isValid(code))
                if state.settings.wakeCode != nil {
                    Button(tr("Wach-Code entfernen", "Remove wake code"), role: .destructive) {
                        state.settings.wakeCode = nil
                        state.updateMissions { list in
                            if let i = list.firstIndex(where: { $0.type == .code }),
                               MissionEngine.canDisable(.code, in: list) { list[i].isEnabled = false }
                        }
                        dismiss()
                    }
                }
            } footer: {
                Text(tr("Schreib den Code auf einen Zettel und leg ihn in einen anderen Raum, z. B. in die Küche. Morgens musst du hingehen, um ihn einzugeben.",
                        "Write the code on a note and put it in another room, e.g. the kitchen. In the morning you have to go there to enter it."))
            }
        }
        .scrollContentBackground(.hidden)
        .background(WachBackground())
        .navigationTitle(tr("Wach-Code", "Wake code"))
    }
}

/// Datenschutzerklärung in der App (Spec 15).
struct PrivacyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                section(tr("Kein Konto, keine Cloud", "No account, no cloud"),
                        tr("Alarme, Ergebnisse und Einstellungen bleiben auf deinem iPhone. Wach! hat keinen Server.",
                           "Alarms, results and settings stay on your iPhone. Wach! has no server."))
                section(tr("Kamera", "Camera"),
                        tr("Fotos für Missionen werden nur auf dem Gerät ausgewertet und nie gespeichert oder gesendet.",
                           "Mission photos are analysed on the device only and never stored or sent."))
                section(tr("Bewegung", "Motion"),
                        tr("Schütteln und Schritte werden nur während der Mission gemessen.",
                           "Shaking and steps are only measured during the mission."))
                section(tr("Nutzungsstatistik", "Usage statistics"),
                        tr("Nur mit deiner Zustimmung. Ereignisse werden lokal gezählt und verlassen das Gerät nicht. Keine Werbe-ID, kein Standort.",
                           "Only with your consent. Events are counted locally and never leave the device. No advertising ID, no location."))
                section(tr("Käufe", "Purchases"),
                        tr("Käufe wickelt Apple ab. Wach! sieht keine Zahlungsdaten.",
                           "Apple processes purchases. Wach! never sees payment details."))
                section(tr("Löschen", "Deletion"),
                        tr("Einstellungen → App zurücksetzen löscht alle Daten. Das Löschen der App ebenfalls.",
                           "Settings → Reset app deletes all data. So does deleting the app."))
            }
            .padding(WachSpacing.screenHorizontal)
        }
        .background(WachBackground())
        .navigationTitle(tr("Datenschutz", "Privacy"))
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(WachFont.bodyStrong).foregroundStyle(Color.wachText)
            Text(text).font(WachFont.body).foregroundStyle(Color.wachTextSecondary)
        }
    }
}

import SwiftUI

/// Tab-Navigation (Spec 6): Home, Alarme, Insights, Einstellungen.
struct RootView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        TabView(selection: $state.selectedTab) {
            HomeView()
                .tabItem { Label("Home", systemImage: "sun.max.fill") }
                .tag(AppState.Tab.home)
            AlarmListView()
                .tabItem { Label(tr("Alarme", "Alarms"), systemImage: "alarm.fill") }
                .tag(AppState.Tab.alarms)
            InsightsView()
                .tabItem { Label("Insights", systemImage: "chart.bar.fill") }
                .tag(AppState.Tab.insights)
            SettingsView(purchases: state.purchases)
                .tabItem { Label(tr("Einstellungen", "Settings"), systemImage: "gearshape.fill") }
                .tag(AppState.Tab.settings)
        }
        .confirmationDialog(tr("Neue Zeitzone", "New time zone"), isPresented: timeZoneBinding, titleVisibility: .visible) {
            Button(tr("Ortszeit", "Local time")) { Task { await state.answerTimeZone(useLocal: true) } }
            Button(tr("Heimatzeit", "Home time")) { Task { await state.answerTimeZone(useLocal: false) } }
        } message: {
            if let question = state.timeZoneQuestion {
                Text(tr("Du bist jetzt in „\(question.localName)“. Sollen deine Alarme nach Ortszeit klingeln oder in der Heimatzeit (\(question.homeName)) bleiben?",
                        "You are now in “\(question.localName)”. Should your alarms follow local time or stay in home time (\(question.homeName))?"))
            }
        }
    }

    private var timeZoneBinding: Binding<Bool> {
        Binding(get: { state.timeZoneQuestion != nil },
                set: { shown in
                    // Wegtippen ohne Wahl: Heimatzeit bleibt, Frage kommt beim nächsten Öffnen wieder.
                    if !shown, state.timeZoneQuestion != nil {
                        state.timeZoneQuestion = nil
                    }
                })
    }
}

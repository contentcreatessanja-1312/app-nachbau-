import SwiftUI

/// Tab-Navigation (Spec 6). Insights und Einstellungen folgen in Phase 9.
struct RootView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Home", systemImage: "sun.max.fill") }
            AlarmListView()
                .tabItem { Label("Alarme", systemImage: "alarm.fill") }
        }
        .confirmationDialog(timeZoneTitle, isPresented: timeZoneBinding, titleVisibility: .visible) {
            Button("Ortszeit") { Task { await state.answerTimeZone(useLocal: true) } }
            Button("Heimatzeit") { Task { await state.answerTimeZone(useLocal: false) } }
        } message: {
            if let question = state.timeZoneQuestion {
                Text("Du bist jetzt in „\(question.localName)“. Sollen deine Alarme nach Ortszeit klingeln oder in der Heimatzeit (\(question.homeName)) bleiben?")
            }
        }
    }

    private var timeZoneTitle: String { "Neue Zeitzone" }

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

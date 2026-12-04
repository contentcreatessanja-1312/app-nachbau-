import SwiftUI

@main
struct WachApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var state = AppState()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                if showSplash {
                    SplashView().transition(.opacity)
                }
            }
            .environmentObject(state)
            .preferredColorScheme(.dark)
            .tint(.wachPrimary)
            .fullScreenCover(item: $state.ringing) { session in
                RingingView(session: session)
                    .environmentObject(state)
                    .interactiveDismissDisabled()
            }
            .task {
                // Splash maximal 0,8 Sekunden.
                try? await Task.sleep(for: .milliseconds(800))
                withAnimation(.easeOut(duration: 0.25)) { showSplash = false }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    Task { await state.refresh() }
                }
            }
        }
    }
}

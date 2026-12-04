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
                if state.onboardingDone {
                    RootView()
                } else {
                    OnboardingView()
                }
                if showSplash {
                    SplashView().transition(.opacity)
                }
            }
            .environmentObject(state)
            .preferredColorScheme(.dark)
            .tint(.wachPrimary)
            .fullScreenCover(item: $state.ringing) { session in
                RingingView(session: session, audio: state.audio)
                    .environmentObject(state)
                    .interactiveDismissDisabled()
            }
            .sheet(isPresented: $state.showPaywall) {
                PaywallView(purchases: state.purchases)
                    .environmentObject(state)
            }
            .task {
                // Splash maximal 0,8 Sekunden.
                try? await Task.sleep(for: .milliseconds(800))
                withAnimation(.easeOut(duration: 0.25)) { showSplash = false }
                await state.purchases.refreshEntitlements()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    Task {
                        await state.purchases.refreshEntitlements()
                        await state.refresh()
                    }
                }
            }
        }
    }
}

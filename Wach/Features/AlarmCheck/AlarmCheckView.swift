import SwiftUI
import UIKit

struct AlarmCheckView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var testMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                WachBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 14) {
                            StatusIcon(status: state.reliability.overall)
                            Text(headline)
                                .font(WachFont.sectionTitle)
                                .foregroundStyle(Color.wachText)
                        }
                        .padding(.bottom, 4)

                        ForEach(state.reliability.checks) { check in
                            checkRow(check)
                        }

                        testSection.padding(.top, 16)
                    }
                    .padding(.horizontal, WachSpacing.screenHorizontal)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Alarm-Check")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                PrimaryButton(title: state.reliability.overall == .ok ? "Alles ist bereit" : "Schließen") { dismiss() }
                    .padding(.horizontal, WachSpacing.screenHorizontal)
                    .padding(.vertical, 8)
            }
            .task { await state.refresh() }
        }
    }

    private var headline: String {
        switch state.reliability.overall {
        case .ok: return "Dein Alarm ist bereit."
        case .warning: return "Fast bereit. Ein Punkt braucht Aufmerksamkeit."
        case .critical: return "Dein Alarm ist gefährdet."
        }
    }

    private func checkRow(_ check: ReliabilityCheck) -> some View {
        WachCard {
            HStack(alignment: .top, spacing: 14) {
                StatusIcon(status: check.status).scaleEffect(0.8)
                VStack(alignment: .leading, spacing: 6) {
                    Text(check.title).font(WachFont.bodyStrong).foregroundStyle(Color.wachText)
                    Text(check.detail).font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
                    if let fix = check.fix {
                        Button("Beheben") { perform(fix) }
                            .font(WachFont.caption.weight(.bold))
                            .foregroundStyle(Color.wachPrimary)
                            .padding(.top, 4)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var testSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Test").overlineStyle()
            Text("Plane einen Alarm in einer Minute. Sperr dann dein iPhone und warte. So siehst du, dass Wach! wirklich klingelt.")
                .font(WachFont.caption)
                .foregroundStyle(Color.wachTextSecondary)
            SecondaryButton(title: "Test-Alarm in 1 Minute", systemImage: "alarm") {
                Task {
                    do {
                        try await state.createTestAlarm()
                        testMessage = "Test-Alarm um \(WachFormat.time(Date().addingTimeInterval(60))) geplant."
                    } catch {
                        testMessage = "Test-Alarm konnte nicht gespeichert werden."
                    }
                }
            }
            if let testMessage {
                Text(testMessage).font(WachFont.caption).foregroundStyle(Color.wachPrimary)
            }
        }
    }

    private func perform(_ fix: ReliabilityCheck.Fix) {
        switch fix {
        case .requestPermissions:
            Task { await state.requestPermissions() }
        case .openSettings:
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        case .openNotificationSettings:
            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
        }
    }
}

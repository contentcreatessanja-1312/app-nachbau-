import SwiftUI
import UIKit
import WachCore

/// Vollbild-Weckscreen. Kein Weg zurück, außer über „Ich bin wach“.
///
/// In Schritt 4 kommt hier die erste Mission (Rechnen) und der Notausstieg dazu.
struct RingingView: View {
    @EnvironmentObject private var state: AppState
    let session: RingingSession
    @State private var isCompleting = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x0A0E1A), Color(hex: 0x120F1C)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                Text(WachFormat.time(session.key.occurrence))
                    .font(.system(.title2, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color.wachPrimary)
                Text("Aufstehen!")
                    .font(.system(size: 48, weight: .heavy))
                    .foregroundStyle(Color.wachText)
                    .padding(.top, 4)
                Text(session.alarm.label.isEmpty ? "Zeit, wach zu werden." : session.alarm.label)
                    .font(WachFont.body)
                    .foregroundStyle(Color.wachTextSecondary)
                    .padding(.top, 6)

                Spacer()

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(context.date.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 96, weight: .bold).monospacedDigit())
                        .foregroundStyle(Color.wachText)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Es ist \(context.date.formatted(date: .omitted, time: .shortened))")
                }

                Spacer()

                if session.alarm.backupEnabled {
                    Label("Backup-Alarme um \(WachFormat.time(session.key.occurrence.addingTimeInterval(5 * 60))) und \(WachFormat.time(session.key.occurrence.addingTimeInterval(10 * 60))) sind bereit.",
                          systemImage: "arrow.clockwise")
                        .font(WachFont.caption)
                        .foregroundStyle(Color.wachTextSecondary)
                        .padding(.bottom, 16)
                }

                PrimaryButton(title: "Ich bin wach", systemImage: "sun.max.fill", isEnabled: !isCompleting) {
                    isCompleting = true
                    Task { await state.completeWake() }
                }

                if session.alarm.partnerMode != .off {
                    Text(session.alarm.partnerMode == .vibration
                         ? "Partner-Modus aktiv · Nur Vibration"
                         : "Partner-Modus aktiv · Kopfhörer")
                        .font(WachFont.caption)
                        .foregroundStyle(Color.wachPrimary)
                        .padding(.top, 14)
                }
            }
            .padding(.horizontal, WachSpacing.screenHorizontal)
            .padding(.vertical, 24)
        }
        .statusBarHidden()
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

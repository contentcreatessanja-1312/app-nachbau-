import SwiftUI
import WachCore

struct HomeView: View {
    @EnvironmentObject private var state: AppState
    @State private var editing: AlarmEditorTarget?
    @State private var showCheck = false

    var body: some View {
        ZStack {
            WachBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    if let banner = state.banner { bannerView(banner) }
                    if let error = state.store.lastError { errorView(error) }
                    if !state.scheduler.supportsSystemAlarms {
                        warningView(AlarmReliabilityMonitor.fallbackWarning)
                    }

                    if let next = state.nextRing {
                        AlarmCard(alarm: next.alarm, date: next.date)
                            .onTapGesture { editing = .existing(next.alarm) }
                            .accessibilityAddTraits(.isButton)
                    } else {
                        EmptyAlarmCard()
                    }

                    AlarmCheckCard(status: state.reliability.overall, checks: state.reliability.checks) {
                        showCheck = true
                    }

                    HomeStatsRow(stats: state.stats)

                    if state.access.routineAvailable {
                        RoutineCard()
                    }
                }
                .padding(.horizontal, WachSpacing.screenHorizontal)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .refreshable { await state.refresh() }
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: tr("Alarm hinzufügen", "Add alarm"), systemImage: "plus") { editing = .new }
                .padding(.horizontal, WachSpacing.screenHorizontal)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .background(
                    LinearGradient(colors: [.wachBackgroundDeep.opacity(0), .wachBackgroundDeep],
                                   startPoint: .top, endPoint: .center)
                        .ignoresSafeArea()
                )
        }
        .sheet(item: $editing) { target in
            AlarmEditorView(alarm: target.alarm)
        }
        .sheet(isPresented: $showCheck) {
            AlarmCheckView()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(WachFormat.greeting())
                .font(WachFont.body)
                .foregroundStyle(Color.wachTextSecondary)
            Text(headline)
                .font(.system(.title, weight: .bold))
                .foregroundStyle(Color.wachText)
            if state.nextRing != nil {
                StatusPill(text: tr("Alarm aktiv", "Alarm on"))
            } else {
                StatusPill(text: tr("Kein Alarm", "No alarm"), color: .wachTextSecondary)
            }
        }
        .padding(.top, 8)
    }

    private var headline: String {
        guard let next = state.nextRing else { return tr("Wann willst du aufstehen?", "When do you want to get up?") }
        let calendar = Calendar.current
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()),
           calendar.isDate(next.date, inSameDayAs: tomorrow) {
            return tr("Bereit für morgen?", "Ready for tomorrow?")
        }
        return calendar.isDateInToday(next.date) ? tr("Gleich geht’s los.", "Almost time.") : tr("Dein nächster Alarm steht.", "Your next alarm is set.")
    }

    private func bannerView(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "arrow.clockwise.circle.fill").foregroundStyle(Color.wachWarning)
            Text(text).font(WachFont.caption).foregroundStyle(Color.wachText)
            Spacer()
            Button {
                state.banner = nil
            } label: {
                Image(systemName: "xmark").foregroundStyle(Color.wachTextSecondary)
            }
            .accessibilityLabel(tr("Hinweis schließen", "Dismiss"))
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.wachWarning.opacity(0.12)))
    }

    private func warningView(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.wachWarning)
            Text(text).font(WachFont.caption).foregroundStyle(Color.wachText)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.wachWarning.opacity(0.12)))
    }

    private func errorView(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.wachError)
            Text(text).font(WachFont.caption).foregroundStyle(Color.wachText)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.wachError.opacity(0.12)))
    }
}

/// Kompakte Alarm-Check-Karte im Home-Screen.
struct AlarmCheckCard: View {
    let status: ReliabilityCheck.Status
    let checks: [ReliabilityCheck]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(tr("Alarm-Check", "Alarm check"))
                        .font(WachFont.bodyStrong)
                        .foregroundStyle(Color.wachText)
                    Text(summary)
                        .font(WachFont.caption)
                        .foregroundStyle(Color.wachTextSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                StatusIcon(status: status)
            }
            .padding(WachSpacing.cardPadding)
            .background(RoundedRectangle(cornerRadius: WachSpacing.cardRadius, style: .continuous).fill(Color.wachCardLight))
        }
        .buttonStyle(PressableStyle())
        .accessibilityHint(tr("Öffnet den Alarm-Check", "Opens the alarm check"))
    }

    private var summary: String {
        let problems = checks.filter { $0.status != .ok }
        if checks.isEmpty { return tr("Wird geprüft …", "Checking …") }
        if problems.isEmpty { return tr("Alles ist bereit.", "Everything is ready.") }
        if problems.count == 1 { return problems[0].title }
        return tr("\(problems.count) Dinge brauchen Aufmerksamkeit.", "\(problems.count) things need attention.")
    }
}

struct StatusIcon: View {
    let status: ReliabilityCheck.Status

    var body: some View {
        ZStack {
            Circle().fill(color).frame(width: 32, height: 32)
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color.wachOnPrimary)
        }
        .accessibilityLabel(label)
    }

    private var color: Color {
        switch status {
        case .ok: return .wachPrimary
        case .warning: return .wachWarning
        case .critical: return .wachError
        }
    }

    private var symbol: String {
        switch status {
        case .ok: return "checkmark"
        case .warning: return "exclamationmark"
        case .critical: return "xmark"
        }
    }

    private var label: String {
        switch status {
        case .ok: return tr("Bereit", "Ready")
        case .warning: return tr("Braucht Aufmerksamkeit", "Needs attention")
        case .critical: return tr("Alarm gefährdet", "Alarm at risk")
        }
    }
}

/// Was der Editor öffnet: neuer Alarm oder ein bestehender.
enum AlarmEditorTarget: Identifiable {
    case new
    case existing(Alarm)

    var id: String {
        switch self {
        case .new: return "new"
        case .existing(let alarm): return alarm.id.uuidString
        }
    }

    var alarm: Alarm? {
        if case .existing(let alarm) = self { return alarm }
        return nil
    }
}

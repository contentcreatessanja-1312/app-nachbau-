import SwiftUI
import WachCore

/// Alle Alarme: an/aus, Wischen zum Löschen oder Duplizieren (Spec 5.2).
struct AlarmListView: View {
    @EnvironmentObject private var state: AppState
    @State private var editing: AlarmEditorTarget?

    var body: some View {
        NavigationStack {
            ZStack {
                WachBackground()
                if state.alarms.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationTitle("Alarme")
            .toolbarBackground(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                PrimaryButton(title: "Neuer Alarm", systemImage: "plus") { editing = .new }
                    .padding(.horizontal, WachSpacing.screenHorizontal)
                    .padding(.vertical, 8)
            }
            .sheet(item: $editing) { target in
                AlarmEditorView(alarm: target.alarm)
            }
        }
    }

    private var list: some View {
        List {
            ForEach(sortedAlarms) { alarm in
                AlarmRow(alarm: alarm) { enabled in
                    Task { await state.setEnabled(enabled, id: alarm.id) }
                }
                .onTapGesture { editing = .existing(alarm) }
                .accessibilityAction(named: "Bearbeiten") { editing = .existing(alarm) }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        Task { await state.delete(id: alarm.id) }
                    } label: {
                        Label("Löschen", systemImage: "trash")
                    }
                }
                .swipeActions(edge: .leading) {
                    Button {
                        Task { await state.duplicate(alarm) }
                    } label: {
                        Label("Duplizieren", systemImage: "plus.square.on.square")
                    }
                    .tint(.wachPrimary)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 6, leading: WachSpacing.screenHorizontal,
                                          bottom: 6, trailing: WachSpacing.screenHorizontal))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await state.refresh() }
    }

    /// Nach Uhrzeit sortiert, aktive zuerst.
    private var sortedAlarms: [Alarm] {
        let calendar = Calendar.current
        func minutes(_ alarm: Alarm) -> Int {
            let c = calendar.dateComponents([.hour, .minute], from: alarm.time)
            return (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }
        return state.alarms.sorted {
            if $0.isEnabled != $1.isEnabled { return $0.isEnabled }
            return minutes($0) < minutes($1)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "alarm")
                .font(.system(size: 48, weight: .semibold))
                .foregroundStyle(Color.wachPrimary)
            Text("Noch kein Alarm. Füge deinen ersten hinzu.")
                .font(WachFont.body)
                .foregroundStyle(Color.wachText)
                .multilineTextAlignment(.center)
        }
        .padding(WachSpacing.screenHorizontal)
    }
}

import SwiftUI
import WachCore

/// Kennzahlen im Home-Screen (Spec 5.2).
struct HomeStatsRow: View {
    let stats: WakeStats

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                StatCard(label: tr("LETZTE WOCHE", "LAST WEEK"),
                         value: "\(stats.last7.succeeded)/7",
                         footnote: tr("Tage wach geworden", "days woken up"),
                         highlight: stats.last7.succeeded >= 5)
                StatCard(label: tr("WACH-RATE", "AWAKE RATE"),
                         value: stats.verifiedRate.map(WachFormat.percent) ?? "–",
                         footnote: tr("bestätigt wach", "confirmed awake"))
            }
            StatCard(label: "STREAK",
                     value: "\(stats.streak)",
                     footnote: trCount(stats.streak, "Tag in Folge", "Tage in Folge", "day in a row", "days in a row"),
                     highlight: stats.streak >= 3)
        }
    }
}

/// Morgenroutine (Spec 5.2): kurze Aufgaben nach dem Aufstehen, täglich neu abhakbar.
struct RoutineCard: View {
    @EnvironmentObject private var state: AppState
    @State private var tasks: [SettingsStore.RoutineTask] = []
    @State private var done: Set<UUID> = []
    @State private var newTitle = ""
    @State private var adding = false

    var body: some View {
        WachCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(tr("MORGENROUTINE", "MORNING ROUTINE")).overlineStyle()
                    Spacer()
                    Text("\(done.intersection(tasks.map(\.id)).count)/\(tasks.count)")
                        .font(WachFont.caption.weight(.bold))
                        .foregroundStyle(Color.wachPrimary)
                }
                ForEach(tasks) { task in
                    Button {
                        toggle(task.id)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: done.contains(task.id) ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 22))
                                .foregroundStyle(done.contains(task.id) ? Color.wachPrimary : Color.wachTextSecondary)
                            Text(task.title)
                                .font(WachFont.body)
                                .foregroundStyle(Color.wachText)
                                .strikethrough(done.contains(task.id))
                            Spacer()
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(done.contains(task.id) ? .isSelected : [])
                    .contextMenu {
                        Button(tr("Löschen", "Delete"), role: .destructive) { remove(task.id) }
                    }
                }
                if adding {
                    HStack {
                        TextField(tr("Neue Aufgabe", "New task"), text: $newTitle)
                            .textFieldStyle(.plain)
                            .foregroundStyle(Color.wachText)
                            .submitLabel(.done)
                            .onSubmit(add)
                        Button(tr("Hinzufügen", "Add"), action: add)
                            .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .frame(minHeight: 44)
                } else {
                    Button {
                        adding = true
                    } label: {
                        Label(tr("Aufgabe hinzufügen", "Add task"), systemImage: "plus")
                            .font(WachFont.caption.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    .foregroundStyle(Color.wachPrimary)
                }
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        tasks = state.settings.routineTasks
        done = state.settings.routineDone(on: Date())
    }

    private func toggle(_ id: UUID) {
        if done.contains(id) { done.remove(id) } else { done.insert(id) }
        state.settings.setRoutineDone(done, on: Date())
    }

    private func add() {
        let title = String(newTitle.trimmingCharacters(in: .whitespaces).prefix(40))
        guard !title.isEmpty else { return }
        tasks.append(.init(title: title))
        state.settings.routineTasks = tasks
        newTitle = ""
        adding = false
    }

    private func remove(_ id: UUID) {
        tasks.removeAll { $0.id == id }
        done.remove(id)
        state.settings.routineTasks = tasks
        state.settings.setRoutineDone(done, on: Date())
    }
}

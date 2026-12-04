import Charts
import SwiftUI
import WachCore

/// Insights (Spec 5.10): ehrliche Zahlen, keine medizinischen Aussagen.
struct InsightsView: View {
    @EnvironmentObject private var state: AppState
    @State private var range = 7
    @State private var csvURL: URL?

    var body: some View {
        NavigationStack {
            ZStack {
                WachBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Picker(tr("Zeitraum", "Range"), selection: $range) {
                            Text(tr("7 Tage", "7 days")).tag(7)
                            Text(tr("30 Tage", "30 days")).tag(30)
                        }
                        .pickerStyle(.segmented)

                        let stats = state.stats
                        let hits = range == 7 ? stats.last7 : stats.last30
                        if state.countedResults.isEmpty {
                            WachCard {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(tr("Noch keine Daten", "No data yet")).font(WachFont.bodyStrong).foregroundStyle(Color.wachText)
                                    Text(tr("Nach deinem ersten Weckvorgang siehst du hier, wie es läuft.",
                                            "After your first wake-up you'll see how it's going here."))
                                        .font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
                                }
                            }
                        }

                        HStack(spacing: 12) {
                            StatCard(label: tr("AUFGESTANDEN", "GOT UP"),
                                     value: "\(hits.succeeded)/\(range)",
                                     footnote: tr("Tage", "days"), highlight: true)
                            StatCard(label: "STREAK", value: "\(stats.streak)",
                                     footnote: trCount(stats.streak, "Tag", "Tage", "day", "days"))
                        }
                        HStack(spacing: 12) {
                            StatCard(label: tr("WACH-RATE", "AWAKE RATE"),
                                     value: stats.verifiedRate.map(WachFormat.percent) ?? "–",
                                     footnote: tr("bestätigt (30 Tage)", "confirmed (30 days)"))
                            StatCard(label: tr("Ø ZEIT", "AVG TIME"),
                                     value: stats.averageDuration.map(WachFormat.countdown) ?? "–",
                                     footnote: tr("bis die Mission geschafft war", "until the mission was done"))
                        }
                        if let best = stats.bestMission {
                            WachCard {
                                HStack(spacing: 14) {
                                    Image(systemName: best.symbol).font(.system(size: 26)).foregroundStyle(Color.wachPrimary)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(tr("BESTE MISSION", "BEST MISSION")).overlineStyle()
                                        Text(best.title).font(WachFont.bodyStrong).foregroundStyle(Color.wachText)
                                    }
                                }
                            }
                        }

                        chart

                        Text(tr("Wach! misst, wann du eine Mission geschafft hast – nicht deinen Schlaf.",
                                "Wach! measures when you finished a mission – not your sleep."))
                            .font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)

                        if let url = csvURL, !state.countedResults.isEmpty {
                            ShareLink(item: url) {
                                Label(tr("Als CSV exportieren", "Export as CSV"), systemImage: "square.and.arrow.up")
                                    .font(WachFont.bodyStrong)
                                    .frame(maxWidth: .infinity, minHeight: 52)
                                    .foregroundStyle(Color.wachText)
                                    .background(RoundedRectangle(cornerRadius: 18).fill(Color.wachCardLight))
                            }
                        }
                    }
                    .padding(.horizontal, WachSpacing.screenHorizontal)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("Insights")
            .task(id: state.results.results.count) { csvURL = state.results.exportCSV() }
        }
    }

    private struct DayPoint: Identifiable {
        let day: Date
        let minutes: Double
        let succeeded: Bool
        var id: Date { day }
    }

    private var points: [DayPoint] {
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -(range - 1), to: calendar.startOfDay(for: Date())) ?? Date()
        let recent = state.countedResults.filter { $0.date >= start }
        let byDay = Dictionary(grouping: recent) { calendar.startOfDay(for: $0.date) }
        return byDay.map { day, list in
            let best = list.filter(\.succeeded).map(\.duration).min()
            return DayPoint(day: day, minutes: (best ?? 0) / 60, succeeded: best != nil)
        }
        .sorted { $0.day < $1.day }
    }

    @ViewBuilder
    private var chart: some View {
        if !points.isEmpty {
            WachCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("MINUTEN BIS WACH", "MINUTES TO AWAKE")).overlineStyle()
                    Chart(points) { point in
                        BarMark(x: .value(tr("Tag", "Day"), point.day, unit: .day),
                                y: .value(tr("Minuten", "Minutes"), point.succeeded ? point.minutes : 0.2))
                            .foregroundStyle(point.succeeded ? Color.wachPrimary : Color.wachError)
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day, count: range == 7 ? 1 : 7)) {
                            AxisValueLabel(format: .dateTime.weekday(.narrow))
                        }
                    }
                    .frame(height: 160)
                    .accessibilityLabel(tr("Diagramm der Weckzeiten", "Chart of wake-up times"))
                }
            }
        }
    }
}

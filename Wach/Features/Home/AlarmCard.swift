import SwiftUI
import WachCore

/// Große Karte mit dem nächsten Alarm.
struct AlarmCard: View {
    let alarm: Alarm
    let date: Date

    /// Fortschritt der Nacht: die letzten 12 Stunden vor dem Alarm.
    private static let window: TimeInterval = 12 * 3600

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let remaining = max(0, date.timeIntervalSince(context.date))
            WachCard {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Nächster Alarm").overlineStyle()

                    Text(WachFormat.time(date))
                        .font(WachFont.bigNumber)
                        .foregroundStyle(Color.wachText)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)

                    Text(subtitle(now: context.date))
                        .font(WachFont.body)
                        .foregroundStyle(Color.wachTextSecondary)

                    WachProgressBar(progress: 1 - remaining / Self.window)
                        .padding(.top, 4)

                    Text(tr("Noch \(WachFormat.duration(remaining)) Schlaf", "\(WachFormat.duration(remaining)) of sleep left"))
                        .font(WachFont.caption)
                        .foregroundStyle(Color.wachTextSecondary)

                    HStack(spacing: 8) {
                        Chip(text: alarm.wakeLevel.title)
                        if alarm.partnerMode != .off { Chip(text: "Partner") }
                        if alarm.backupEnabled { Chip(text: "Backup") }
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tr("Nächster Alarm \(WachFormat.day(date, now: context.date)) um \(WachFormat.time(date)). Noch \(WachFormat.duration(remaining)) Schlaf.", "Next alarm \(WachFormat.day(date, now: context.date)) at \(WachFormat.time(date)). \(WachFormat.duration(remaining)) of sleep left."))
        }
    }

    private func subtitle(now: Date) -> String {
        let day = WachFormat.day(date, now: now)
        return alarm.label.isEmpty ? day : "\(day) · \(alarm.label)"
    }
}

/// Karte, wenn noch kein Alarm aktiv ist.
struct EmptyAlarmCard: View {
    var body: some View {
        WachCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Nächster Alarm").overlineStyle()
                Text("Kein Alarm aktiv")
                    .font(.system(.title, weight: .bold))
                    .foregroundStyle(Color.wachText)
                Text("Leg deinen ersten Alarm an. Wach! plant ihn mit Backup, damit er sicher klingelt.")
                    .font(WachFont.body)
                    .foregroundStyle(Color.wachTextSecondary)
            }
        }
    }
}

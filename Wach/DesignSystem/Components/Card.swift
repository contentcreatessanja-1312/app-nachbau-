import SwiftUI

/// Dunkle Karte mit feiner Kante.
struct WachCard<Content: View>: View {
    var background: Color = .wachCard
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(WachSpacing.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: WachSpacing.cardRadius, style: .continuous)
                    .fill(background)
            )
            .overlay(
                RoundedRectangle(cornerRadius: WachSpacing.cardRadius, style: .continuous)
                    .strokeBorder(Color.wachDivider.opacity(0.7), lineWidth: 1)
            )
    }
}

/// Kleines Etikett, z. B. „Sanft“ oder „Partner“.
struct Chip: View {
    let text: String
    var isHighlighted = false

    var body: some View {
        Text(text)
            .font(WachFont.caption.weight(.semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .foregroundStyle(isHighlighted ? Color.wachOnPrimary : Color.wachText)
            .background(Capsule().fill(isHighlighted ? Color.wachPrimary : Color.wachCardLight))
    }
}

/// Status-Pill mit Punkt, z. B. „ALARM AKTIV“.
struct StatusPill: View {
    let text: String
    var color: Color = .wachPrimary

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).overlineStyle().foregroundStyle(color)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Capsule().fill(color.opacity(0.12)))
        .accessibilityElement(children: .combine)
    }
}

/// Lime-Fortschrittsbalken.
struct WachProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.wachDivider.opacity(0.8))
                Capsule().fill(Color.wachPrimary)
                    .frame(width: max(8, geo.size.width * min(max(progress, 0), 1)))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

/// Titel, Untertitel und Toggle in Lime.
struct ToggleRow: View {
    let title: String
    var subtitle: String?
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(WachFont.bodyStrong).foregroundStyle(Color.wachText)
                if let subtitle {
                    Text(subtitle).font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
                }
            }
        }
        .tint(.wachPrimary)
    }
}

/// Label, große Zahl, Fußnote.
struct StatCard: View {
    let label: String
    let value: String
    let footnote: String
    var highlight = false

    var body: some View {
        WachCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(label).overlineStyle()
                Text(value)
                    .font(.system(size: 34, weight: .bold).monospacedDigit())
                    .foregroundStyle(highlight ? Color.wachPrimary : Color.wachText)
                Text(footnote).font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

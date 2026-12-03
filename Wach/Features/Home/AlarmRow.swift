import SwiftUI
import WachCore

struct AlarmRow: View {
    let alarm: Alarm
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(WachFormat.time(alarm.time))
                    .font(.system(size: 34, weight: .bold).monospacedDigit())
                    .foregroundStyle(alarm.isEnabled ? Color.wachText : Color.wachTextSecondary)
                Text(alarm.label.isEmpty ? WachFormat.repeatSummary(alarm) : "\(alarm.label) · \(WachFormat.repeatSummary(alarm))")
                    .font(WachFont.caption)
                    .foregroundStyle(Color.wachTextSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Toggle("Alarm aktiv", isOn: Binding(get: { alarm.isEnabled }, set: onToggle))
                .labelsHidden()
                .tint(.wachPrimary)
        }
        .padding(.horizontal, WachSpacing.cardPadding)
        .padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.wachCard))
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}

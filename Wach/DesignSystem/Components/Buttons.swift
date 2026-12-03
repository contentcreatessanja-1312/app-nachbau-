import SwiftUI

/// Lime-Button, schwarze Schrift, volle Breite.
struct PrimaryButton: View {
    let title: String
    var systemImage: String?
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let systemImage { Image(systemName: systemImage).font(.body.weight(.bold)) }
                Text(title).font(.system(.title3).weight(.bold))
            }
            .frame(maxWidth: .infinity, minHeight: WachSpacing.buttonHeight)
            .foregroundStyle(Color.wachOnPrimary)
            .background(Capsule().fill(Color.wachPrimary.opacity(isEnabled ? 1 : 0.35)))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .disabled(!isEnabled)
    }
}

/// Transparenter Button mit 2-pt-Outline.
struct SecondaryButton: View {
    let title: String
    var systemImage: String?
    var tint: Color = .wachText
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title).font(WachFont.bodyStrong)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(tint)
            .overlay(Capsule().strokeBorder(tint.opacity(0.45), lineWidth: 2))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

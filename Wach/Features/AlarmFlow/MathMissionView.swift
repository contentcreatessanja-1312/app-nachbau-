import SwiftUI
import WachCore

/// Mission „Rechnen“: Aufgabe, Eingabefeld, eigenes Tastenfeld.
struct MathMissionView: View {
    @ObservedObject var model: WakeFlowModel

    var body: some View {
        VStack(spacing: 14) {
            Text(model.problem.text + " =")
                .font(.system(size: 52, weight: .bold).monospacedDigit())
                .foregroundStyle(Color.wachText)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityLabel("Aufgabe: \(model.problem.spokenText)")
                .accessibilityAddTraits(.isHeader)

            answerField

            Text(model.feedback?.text ?? " ")
                .font(WachFont.caption)
                .foregroundStyle(model.feedback?.isError == true ? Color.wachError : Color.wachSuccess)
                .multilineTextAlignment(.center)
                .frame(minHeight: 34, alignment: .top)
                .accessibilityHidden(model.feedback == nil)

            NumberPad(canSubmit: !model.input.isEmpty,
                      onDigit: model.type,
                      onDelete: model.deleteLast,
                      onSubmit: model.submit)
        }
        .onChange(of: model.feedback) { _, feedback in
            if let feedback { UIAccessibility.post(notification: .announcement, argument: feedback.text) }
        }
    }

    private var answerField: some View {
        let isError = model.feedback?.isError == true && model.input.isEmpty
        return Text(model.input.isEmpty ? "?" : model.input)
            .font(.system(size: 40, weight: .bold).monospacedDigit())
            .foregroundStyle(model.input.isEmpty ? Color.wachTextSecondary : Color.wachText)
            .frame(maxWidth: .infinity, minHeight: 68)
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.wachCard))
            .overlay(RoundedRectangle(cornerRadius: 18)
                .strokeBorder(isError ? Color.wachError : Color.wachDivider, lineWidth: 2))
            .modifier(ShakeEffect(animatableData: CGFloat(model.errorCount)))
            .animation(.default, value: model.errorCount)
            .accessibilityLabel(model.input.isEmpty ? "Antwort, leer" : "Antwort: \(model.input)")
    }
}

/// Großes Zahlenfeld: 1–9, Löschen, 0, Bestätigen.
struct NumberPad: View {
    let canSubmit: Bool
    let onDigit: (Int) -> Void
    let onDelete: () -> Void
    let onSubmit: () -> Void

    private let rows = [[1, 2, 3], [4, 5, 6], [7, 8, 9]]

    var body: some View {
        VStack(spacing: 10) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { digit in
                        key(Text("\(digit)"), label: "\(digit)") { onDigit(digit) }
                    }
                }
            }
            HStack(spacing: 10) {
                key(Image(systemName: "delete.left"), label: "Löschen", action: onDelete)
                key(Text("0"), label: "0") { onDigit(0) }
                Button(action: onSubmit) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 26, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .foregroundStyle(Color.wachOnPrimary)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color.wachPrimary.opacity(canSubmit ? 1 : 0.35)))
                }
                .buttonStyle(PressableStyle())
                .disabled(!canSubmit)
                .accessibilityLabel("Antwort prüfen")
            }
        }
    }

    private func key<Label: View>(_ content: Label, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            content
                .font(.system(size: 28, weight: .semibold).monospacedDigit())
                .frame(maxWidth: .infinity, minHeight: 60)
                .foregroundStyle(Color.wachText)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color.wachCardLight))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

/// Kurzes Schütteln bei falscher Antwort.
struct ShakeEffect: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        guard !UIAccessibility.isReduceMotionEnabled else { return ProjectionTransform(.identity) }
        return ProjectionTransform(CGAffineTransform(translationX: 8 * sin(animatableData * .pi * 4), y: 0))
    }
}

/// Notausstieg: 5 Sekunden halten. Mit VoiceOver: Aktion und Bestätigung.
struct EmergencyExitButton: View {
    let action: () -> Void
    @State private var progress: CGFloat = 0
    @State private var confirm = false

    static let holdDuration: Double = 5

    var body: some View {
        Text("Notausstieg: 5 Sekunden halten")
            .font(WachFont.caption.weight(.bold))
            .foregroundStyle(Color.wachTextSecondary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(alignment: .leading) {
                GeometryReader { geo in
                    Rectangle().fill(Color.wachError.opacity(0.35)).frame(width: geo.size.width * progress)
                }
            }
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(Color.wachDivider, lineWidth: 1.5))
            .contentShape(Capsule())
            .onLongPressGesture(minimumDuration: Self.holdDuration, maximumDistance: 50) {
                action()
            } onPressingChanged: { pressing in
                if pressing {
                    withAnimation(.linear(duration: Self.holdDuration)) { progress = 1 }
                } else {
                    withAnimation(.easeOut(duration: 0.2)) { progress = 0 }
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Notausstieg")
            .accessibilityHint("Beendet den Alarm ohne Mission.")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { confirm = true }
            .alert("Alarm wirklich beenden?", isPresented: $confirm) {
                Button("Alarm beenden", role: .destructive, action: action)
                Button("Weiter wach werden", role: .cancel) {}
            } message: {
                Text("Die Backup-Alarme für heute werden entfernt.")
            }
    }
}

import SwiftUI

/// Farben aus der Spec (Abschnitt 6). Die App ist immer dunkel.
extension Color {
    static let wachBackground = Color(hex: 0x0A0E1A)
    static let wachBackgroundDeep = Color(hex: 0x060912)
    static let wachCard = Color(hex: 0x161D2E)
    static let wachCardLight = Color(hex: 0x1C253A)
    static let wachPrimary = Color(hex: 0xC6FF4A)
    static let wachText = Color(hex: 0xF5F7FA)
    static let wachTextSecondary = Color(hex: 0x96A0B4)
    static let wachError = Color(hex: 0xFF6B6B)
    static let wachSuccess = Color(hex: 0x7BE495)
    static let wachWarning = Color(hex: 0xFFC857)
    static let wachDivider = Color(hex: 0x2D3A56)
    /// Schrift auf Lime-Flächen.
    static let wachOnPrimary = Color(hex: 0x0A0E1A)

    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// Hintergrund aller Screens: dunkler Verlauf wie in den Referenzbildern.
struct WachBackground: View {
    var body: some View {
        LinearGradient(colors: [.wachBackground, .wachBackgroundDeep], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

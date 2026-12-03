import SwiftUI

/// Typografie. Die pt-Werte der Spec stammen aus den @2x-Mockups und sind hier
/// auf echte iOS-Punkte umgerechnet (siehe DECISIONS.md). Alle Stile skalieren mit Dynamic Type.
enum WachFont {
    /// Große Uhrzeit (AlarmCard, Weckscreen).
    static let bigNumber = Font.system(size: 76, weight: .bold, design: .default).monospacedDigit()
    /// Headline (Onboarding, Weckscreen).
    static let title = Font.system(.largeTitle, design: .default).weight(.bold)
    static let sectionTitle = Font.system(.title3).weight(.semibold)
    static let body = Font.system(.body)
    static let bodyStrong = Font.system(.body).weight(.semibold)
    static let caption = Font.system(.footnote).weight(.medium)
    /// Kleine Großbuchstaben-Labels wie „NÄCHSTER ALARM“.
    static let overline = Font.system(.caption).weight(.bold)
}

enum WachSpacing {
    static let screenHorizontal: CGFloat = 24
    static let section: CGFloat = 32
    static let cardPadding: CGFloat = 20
    static let cardRadius: CGFloat = 24
    static let buttonHeight: CGFloat = 60
}

extension View {
    func overlineStyle() -> some View {
        self.font(WachFont.overline)
            .tracking(0.8)
            .textCase(.uppercase)
            .foregroundStyle(Color.wachTextSecondary)
    }
}

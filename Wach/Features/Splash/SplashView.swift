import SwiftUI

struct SplashView: View {
    var body: some View {
        ZStack {
            WachBackground()
            Text("WACH!")
                .font(.system(size: 44, weight: .heavy))
                .tracking(1)
                .foregroundStyle(Color.wachPrimary)
                .accessibilityLabel("Wach!")
        }
    }
}

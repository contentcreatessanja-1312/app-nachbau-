import StoreKit
import SwiftUI
import WachCore

/// Paywall (Spec 5.9): ehrlich, ohne Countdown. Wiederherstellen und Lifetime immer sichtbar.
struct PaywallView: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject var purchases: PurchaseManager
    @Environment(\.dismiss) private var dismiss
    @State private var selectedID = PurchaseManager.yearlyID
    @State private var showPrivacy = false

    var body: some View {
        ZStack {
            WachBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(Color.wachTextSecondary)
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityLabel(tr("Schließen", "Close"))
                    }
                    Text("Wach! Plus")
                        .font(WachFont.title).foregroundStyle(Color.wachText)
                    Text(tr("Du bist \(state.stats.last30.succeeded)-mal mit Wach! aufgestanden. Bleib dabei.",
                            "You've got up with Wach! \(state.stats.last30.succeeded) times. Keep it going."))
                        .font(WachFont.body).foregroundStyle(Color.wachTextSecondary)

                    VStack(alignment: .leading, spacing: 12) {
                        feature("infinity", tr("Unbegrenzt viele Alarme", "Unlimited alarms"))
                        feature("camera.fill", tr("Alle Missionen: Foto, Schritte, Zahnbürste, Licht, Wach-Code", "All missions: photo, steps, toothbrush, light, wake code"))
                        feature("person.2.fill", tr("Partner-Modus", "Partner mode"))
                        feature("checkmark.seal.fill", tr("Wach-Bestätigung nach 5 Minuten", "Awake check after 5 minutes"))
                        feature("checklist", tr("Morgenroutine", "Morning routine"))
                    }

                    Text(tr("Kostenlos bleibt: 1 Alarm, Rechnen, Schütteln, Memory und die Backup-Alarme.",
                            "Always free: 1 alarm, math, shake, memory and the backup alarms."))
                        .font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)

                    if purchases.products.isEmpty {
                        if purchases.isLoading {
                            ProgressView().frame(maxWidth: .infinity)
                        } else {
                            Text(tr("Die Angebote konnten nicht geladen werden. Prüfe deine Internetverbindung.",
                                    "Offers could not be loaded. Check your internet connection."))
                                .font(WachFont.caption).foregroundStyle(Color.wachWarning)
                            SecondaryButton(title: tr("Erneut laden", "Reload")) { Task { await purchases.loadProducts() } }
                        }
                    } else {
                        ForEach(purchases.products, id: \.id) { product in
                            productRow(product)
                        }
                    }

                    if let message = purchases.message {
                        Text(message).font(WachFont.caption).foregroundStyle(Color.wachError)
                    }

                    PrimaryButton(title: buyTitle, isEnabled: selectedProduct != nil && !purchases.isLoading) {
                        guard let product = selectedProduct else { return }
                        Task {
                            Analytics.shared.track(.purchaseStarted, ["product": product.id])
                            if await purchases.purchase(product) {
                                Analytics.shared.track(.purchaseCompleted, ["product": product.id])
                                dismiss()
                            } else {
                                Analytics.shared.track(.purchaseFailed, ["product": product.id])
                            }
                        }
                    }

                    HStack {
                        Button(tr("Käufe wiederherstellen", "Restore purchases")) {
                            Task { await purchases.restore() }
                        }
                        Spacer()
                        Button(tr("Nicht jetzt", "Not now")) { dismiss() }
                    }
                    .font(WachFont.caption.weight(.semibold))
                    .foregroundStyle(Color.wachTextSecondary)
                    .frame(minHeight: 44)

                    Text(tr("Abos verlängern sich automatisch, bis du sie mindestens 24 Stunden vor Ablauf in den Einstellungen deines Apple-Kontos kündigst. Deine Alarme klingeln immer – auch ohne Abo.",
                            "Subscriptions renew automatically unless cancelled at least 24 hours before the end of the period in your Apple account settings. Your alarms always ring – with or without a subscription."))
                        .font(.caption2).foregroundStyle(Color.wachTextSecondary)
                    HStack(spacing: 16) {
                        Button(tr("Datenschutz", "Privacy")) { showPrivacy = true }
                        Link(tr("Nutzungsbedingungen", "Terms"), destination: AppLinks.terms)
                    }
                    .font(.caption2)
                }
                .padding(.horizontal, WachSpacing.screenHorizontal)
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $showPrivacy) { NavigationStack { PrivacyView() } }
        .task {
            Analytics.shared.track(.paywallShown)
            if purchases.products.isEmpty { await purchases.loadProducts() }
        }
    }

    private var selectedProduct: Product? { purchases.products.first { $0.id == selectedID } ?? purchases.products.first }

    private var buyTitle: String {
        guard let product = selectedProduct else { return tr("Weiter", "Continue") }
        if product.id == PurchaseManager.yearlyID, product.subscription?.introductoryOffer != nil {
            return tr("Kostenlos testen", "Start free trial")
        }
        return tr("Weiter für \(product.displayPrice)", "Continue for \(product.displayPrice)")
    }

    private func productRow(_ product: Product) -> some View {
        let selected = product.id == selectedProduct?.id
        return Button {
            selectedID = product.id
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected ? Color.wachPrimary : Color.wachTextSecondary)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title(for: product)).font(WachFont.bodyStrong).foregroundStyle(Color.wachText)
                    Text(detail(for: product)).font(WachFont.caption).foregroundStyle(Color.wachTextSecondary)
                }
                Spacer()
                Text(product.displayPrice).font(WachFont.bodyStrong).foregroundStyle(Color.wachText)
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 18)
                .strokeBorder(selected ? Color.wachPrimary : Color.wachDivider, lineWidth: selected ? 2 : 1)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color.wachCard)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func title(for product: Product) -> String {
        switch product.id {
        case PurchaseManager.yearlyID: return tr("Jährlich", "Yearly")
        case PurchaseManager.monthlyID: return tr("Monatlich", "Monthly")
        default: return tr("Einmalig (Lifetime)", "One-time (lifetime)")
        }
    }

    private func detail(for product: Product) -> String {
        switch product.id {
        case PurchaseManager.yearlyID:
            if let offer = product.subscription?.introductoryOffer, offer.paymentMode == .freeTrial {
                let days = offer.period.unit == .day ? offer.period.value : offer.period.value * 7
                return tr("\(days) Tage kostenlos, danach \(product.displayPrice) pro Jahr",
                          "\(days) days free, then \(product.displayPrice) per year")
            }
            return tr("\(product.displayPrice) pro Jahr", "\(product.displayPrice) per year")
        case PurchaseManager.monthlyID:
            return tr("\(product.displayPrice) pro Monat, jederzeit kündbar", "\(product.displayPrice) per month, cancel anytime")
        default:
            return tr("Einmal zahlen, für immer behalten", "Pay once, keep forever")
        }
    }

    private func feature(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).font(WachFont.body).foregroundStyle(Color.wachText)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Color.wachPrimary)
        }
    }
}

enum AppLinks {
    /// Apples Standard-Lizenzvertrag (EULA) für Apps ohne eigene Nutzungsbedingungen.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let subscriptions = URL(string: "https://apps.apple.com/account/subscriptions")!
}

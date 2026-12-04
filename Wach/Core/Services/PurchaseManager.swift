import Foundation
import StoreKit

/// Käufe mit StoreKit 2 (Spec 14). Entitlement „plus“: Monats-, Jahresabo oder Lifetime.
@MainActor
final class PurchaseManager: ObservableObject {
    static let monthlyID = "wach.plus.monthly"
    static let yearlyID = "wach.plus.yearly"
    static let lifetimeID = "wach.lifetime"
    static let productIDs = [yearlyID, monthlyID, lifetimeID]

    @Published private(set) var products: [Product] = []
    @Published private(set) var isPremium = false
    @Published private(set) var isLoading = false
    @Published var message: String?

    private var updates: Task<Void, Never>?
    private let cacheKey = "purchase.isPremiumCache"

    init() {
        // Letzter bekannter Stand, bis StoreKit antwortet (offline am Morgen).
        isPremium = UserDefaults.standard.bool(forKey: cacheKey)
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await self?.refreshEntitlements()
            }
        }
    }

    deinit { updates?.cancel() }

    func loadProducts() async {
        guard products.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            products = Self.productIDs.compactMap { id in loaded.first { $0.id == id } }
            if products.isEmpty {
                message = tr("Die Angebote sind gerade nicht verfügbar. Bitte versuch es später noch einmal.",
                             "Plans are not available right now. Please try again later.")
            }
        } catch {
            message = tr("Preise konnten nicht geladen werden. Prüf deine Internetverbindung.",
                         "Prices could not be loaded. Check your internet connection.")
        }
    }

    func refreshEntitlements() async {
        var premium = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               Self.productIDs.contains(transaction.productID),
               transaction.revocationDate == nil {
                premium = true
            }
        }
        isPremium = premium
        UserDefaults.standard.set(premium, forKey: cacheKey)
    }

    /// - Returns: `true` bei erfolgreichem Kauf.
    func purchase(_ product: Product) async -> Bool {
        Analytics.shared.track(.purchaseStarted, ["product": product.id])
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    message = tr("Der Kauf konnte nicht bestätigt werden.", "The purchase could not be verified.")
                    Analytics.shared.track(.purchaseFailed)
                    return false
                }
                await transaction.finish()
                await refreshEntitlements()
                Analytics.shared.track(.purchaseCompleted, ["product": product.id])
                return true
            case .userCancelled:
                message = tr("Kauf abgebrochen. Es wurde nichts berechnet.", "Purchase cancelled. You were not charged.")
                return false
            case .pending:
                message = tr("Der Kauf wartet auf Freigabe (z. B. durch die Familienfreigabe).",
                             "The purchase is waiting for approval (e.g. Ask to Buy).")
                return false
            @unknown default:
                return false
            }
        } catch {
            message = tr("Der Kauf hat nicht geklappt. Prüf deine Internetverbindung und versuch es erneut.",
                         "The purchase didn't go through. Check your connection and try again.")
            Analytics.shared.track(.purchaseFailed)
            return false
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            message = isPremium
                ? tr("Wach! Plus ist wiederhergestellt.", "Wach! Plus has been restored.")
                : tr("Kein früherer Kauf gefunden.", "No previous purchase found.")
        } catch {
            message = tr("Wiederherstellen fehlgeschlagen. Bitte versuch es später erneut.",
                         "Restore failed. Please try again later.")
        }
    }
}

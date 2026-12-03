import Foundation

/// Nimmt Signale „ein Alarm klingelt gerade“ entgegen, egal ob sie aus einer Benachrichtigung,
/// einem AlarmKit-Button oder dem App-Start kommen, und reicht sie an die Oberfläche weiter.
@MainActor
final class WakeRouter: ObservableObject {
    static let shared = WakeRouter()

    /// Identifier des Termins, der den Weckscreen geöffnet hat.
    @Published var pendingIdentifier: String?

    func open(identifier: String) {
        pendingIdentifier = identifier
    }
}

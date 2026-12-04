import Foundation
import WatchConnectivity

/// Ist eine Apple Watch gekoppelt? Grundlage für den Partner-Modus „Watch“.
///
/// Ohne eigene Watch-App (kommt in 1.1) erreicht der Alarm die Watch über die gespiegelte
/// Mitteilung bzw. den Systemalarm. Akkustand und „am Handgelenk“ sind ohne Watch-App nicht abfragbar.
final class WatchStatus: NSObject, WCSessionDelegate {
    static let shared = WatchStatus()

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    var isPaired: Bool {
        guard WCSession.isSupported() else { return false }
        let session = WCSession.default
        return session.activationState == .activated && session.isPaired
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}

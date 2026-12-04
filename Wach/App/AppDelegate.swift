import UIKit
import UserNotifications
import WachCore

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // Muss vor dem Ende des Starts gesetzt sein, sonst geht ein Tap auf den Alarm verloren.
        UNUserNotificationCenter.current().delegate = self
        AlarmNotificationService().registerCategories()
        WatchStatus.shared.activate()
        return true
    }

    /// App ist offen, während der Alarm fällig wird: direkt in den Weckscreen.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        let identifier = notification.request.identifier
        if PlannedFire.parse(identifier)?.kind.rings == true {
            await MainActor.run { WakeRouter.shared.open(identifier: identifier) }
            // Der Weckscreen spielt den Ton selbst; das Banner bleibt als Rückfallebene.
            return [.banner, .list]
        }
        return [.banner, .list]
    }

    /// Tap auf die Benachrichtigung oder „Aufstehen“.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier != UNNotificationDismissActionIdentifier else { return }
        let identifier = response.notification.request.identifier
        if PlannedFire.parse(identifier)?.kind.rings == true {
            await MainActor.run { WakeRouter.shared.open(identifier: identifier) }
        }
    }
}

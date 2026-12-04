import Foundation
import UIKit

/// Analytics nur mit Einwilligung (Spec 15). Keine Werbe-ID, kein Standort, keine Fotos.
///
/// Version 1.0 hat kein Backend: Ereignisse werden nur lokal gezählt und verlassen das Gerät nicht.
/// So bleibt die Einwilligung ehrlich, und ein späterer Anbieter kann hier angeschlossen werden.
@MainActor
final class Analytics {
    static let shared = Analytics()

    enum Event: String {
        case onboardingStarted = "onboarding_started"
        case onboardingCompleted = "onboarding_completed"
        case alarmCreated = "alarm_created"
        case alarmEnabled = "alarm_enabled"
        case alarmFired = "alarm_fired"
        case missionStarted = "mission_started"
        case missionCompleted = "mission_completed"
        case missionFailed = "mission_failed"
        case alarmCompleted = "alarm_completed"
        case alarmMissed = "alarm_missed"
        case verificationStarted = "verification_started"
        case verificationSuccess = "verification_success"
        case verificationFailed = "verification_failed"
        case paywallShown = "paywall_shown"
        case purchaseStarted = "purchase_started"
        case purchaseCompleted = "purchase_completed"
        case purchaseFailed = "purchase_failed"
        case settingsChanged = "settings_changed"
    }

    private let defaults = UserDefaults.standard
    private let optInKey = "privacy.analyticsOptIn"
    private let countsKey = "privacy.analyticsCounts"

    var isOptedIn: Bool {
        get { defaults.bool(forKey: optInKey) }
        set {
            defaults.set(newValue, forKey: optInKey)
            if !newValue { defaults.removeObject(forKey: countsKey) }
        }
    }

    /// Lokale Zähler je Ereignis (nur bei Einwilligung).
    var counts: [String: Int] { defaults.dictionary(forKey: countsKey) as? [String: Int] ?? [:] }

    func track(_ event: Event, _ properties: [String: String] = [:]) {
        guard isOptedIn else { return }
        var counts = self.counts
        counts[event.rawValue, default: 0] += 1
        defaults.set(counts, forKey: countsKey)
    }

    static var baseProperties: [String: String] {
        ["app_version": SettingsStore.currentAppVersion, "ios_version": UIDevice.current.systemVersion]
    }
}

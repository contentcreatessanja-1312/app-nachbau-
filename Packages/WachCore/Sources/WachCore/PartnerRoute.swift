import Foundation

/// Wie ein Alarm tatsächlich ausgegeben wird, nachdem die Fallback-Kette des Partner-Modus
/// aufgelöst ist: Watch → Kopfhörer → Vibration → sehr leiser Ton.
public enum PartnerRoute: Equatable, Sendable {
    /// Partner-Modus aus: normaler Ton über den Lautsprecher.
    case speaker
    /// Haptik am Handgelenk, iPhone bleibt stumm.
    case watch
    /// Ton über die verbundenen Kopfhörer.
    case headphones
    /// Nur Vibration am iPhone.
    case vibration
    /// Letzte Rückfallebene: sehr leiser Ton.
    case quietTone

    /// Spielt das iPhone hörbaren Ton ab?
    public var playsSound: Bool {
        switch self {
        case .speaker, .headphones, .quietTone: return true
        case .watch, .vibration: return false
        }
    }

    public static func resolve(mode: PartnerMode,
                               watchAvailable: Bool,
                               headphonesConnected: Bool,
                               canVibrate: Bool = true) -> PartnerRoute {
        var chain: [PartnerRoute]
        switch mode {
        case .off: return .speaker
        case .watch: chain = [.watch, .headphones, .vibration, .quietTone]
        case .headphones: chain = [.headphones, .vibration, .quietTone]
        case .vibration: chain = [.vibration, .quietTone]
        }
        chain.removeAll { route in
            switch route {
            case .watch: return !watchAvailable
            case .headphones: return !headphonesConnected
            case .vibration: return !canVibrate
            default: return false
            }
        }
        return chain.first ?? .quietTone
    }
}

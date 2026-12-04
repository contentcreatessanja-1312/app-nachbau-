import Foundation

/// Wach-Bestätigung nach der letzten Mission (Spec 9).
///
/// 1. 5 Minuten warten (Countdown). Überspringen geht nicht.
/// 2. Dann 60 Sekunden Zeit, auf „Ich bin wach“ zu tippen.
/// 3. Keine Reaktion: Alarm erneut, leiser, aber hartnäckig. Nach zwei verpassten Bestätigungen laut.
/// 4. Tippt der Nutzer während des Klingelns, beginnt eine neue Runde mit 5 Minuten Warten.
public struct VerificationFlow: Equatable, Sendable {
    public static let waitDuration: TimeInterval = 5 * 60
    public static let confirmWindow: TimeInterval = 60

    public enum Phase: Equatable, Sendable {
        case waiting(until: Date)
        case confirm(deadline: Date)
        case ringing
        case verified(at: Date)
    }

    public enum Effect: Equatable, Sendable {
        case none
        /// Die Wartezeit ist um: Aufgabe anzeigen.
        case showConfirm
        /// Bestätigung verpasst: Alarm erneut auslösen.
        case ring
        /// Neue Runde nach Klingeln.
        case restarted
        case verified
    }

    public private(set) var phase: Phase
    /// Verpasste Bestätigungen.
    public private(set) var failures: Int
    /// Runde (1, 2, …) – für den Identifier des Sicherheitsalarms.
    public private(set) var round: Int

    public init(start: Date, failures: Int = 0, round: Int = 1) {
        phase = .waiting(until: start.addingTimeInterval(Self.waitDuration))
        self.failures = failures
        self.round = round
    }

    /// Bestätigung verpasst, Alarm klingelt schon (z. B. nach App-Neustart durch den Sicherheitsalarm).
    public static func ringing(failures: Int, round: Int) -> VerificationFlow {
        var flow = VerificationFlow(start: Date(timeIntervalSince1970: 0), failures: failures, round: round)
        flow.phase = .ringing
        return flow
    }

    public var isVerified: Bool { if case .verified = phase { return true } else { return false } }

    /// Wann der Sicherheitsalarm klingeln muss, falls die App bis dahin nicht bestätigt wurde.
    public var safetyAlarmDate: Date? {
        switch phase {
        case .waiting(let until): return until.addingTimeInterval(Self.confirmWindow)
        case .confirm(let deadline): return deadline
        case .ringing, .verified: return nil
        }
    }

    /// Lautstärke beim erneuten Klingeln: erst leise, nach zwei verpassten Bestätigungen voll.
    public var ringVolume: Float { failures >= 2 ? 1 : 0.4 }

    public mutating func tick(now: Date) -> Effect {
        switch phase {
        case .waiting(let until) where now >= until:
            let deadline = until.addingTimeInterval(Self.confirmWindow)
            if now >= deadline {
                // App war zu lange weg: Bestätigung gilt als verpasst.
                phase = .ringing
                failures += 1
                return .ring
            }
            phase = .confirm(deadline: deadline)
            return .showConfirm
        case .confirm(let deadline) where now >= deadline:
            phase = .ringing
            failures += 1
            return .ring
        default:
            return .none
        }
    }

    /// Nutzer tippt auf „Ich bin wach“.
    public mutating func confirm(now: Date) -> Effect {
        switch phase {
        case .confirm:
            phase = .verified(at: now)
            return .verified
        case .ringing:
            round += 1
            phase = .waiting(until: now.addingTimeInterval(Self.waitDuration))
            return .restarted
        case .waiting, .verified:
            // Die Bestätigung darf nicht übersprungen werden.
            return .none
        }
    }

    /// Restzeit der aktuellen Phase.
    public func remaining(at now: Date) -> TimeInterval {
        switch phase {
        case .waiting(let until): return max(0, until.timeIntervalSince(now))
        case .confirm(let deadline): return max(0, deadline.timeIntervalSince(now))
        case .ringing, .verified: return 0
        }
    }
}

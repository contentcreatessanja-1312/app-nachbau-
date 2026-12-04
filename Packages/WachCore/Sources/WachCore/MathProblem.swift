import Foundation

/// Eine Rechenaufgabe der Mission „Rechnen“ (Spec 7).
///
/// - Leicht: Addition bis 20.
/// - Mittel: Addition und Subtraktion bis 50.
/// - Schwer: Multiplikation bis 12.
public struct MathProblem: Equatable, Hashable, Sendable {
    public enum Operation: String, Sendable {
        case add, subtract, multiply

        public var symbol: String {
            switch self {
            case .add: return "+"
            case .subtract: return "−"
            case .multiply: return "×"
            }
        }

        /// Für VoiceOver.
        public var spoken: String {
            switch self {
            case .add: return "plus"
            case .subtract: return "minus"
            case .multiply: return "mal"
            }
        }
    }

    public let lhs: Int
    public let rhs: Int
    public let operation: Operation

    public init(lhs: Int, rhs: Int, operation: Operation) {
        self.lhs = lhs
        self.rhs = rhs
        self.operation = operation
    }

    public var answer: Int {
        switch operation {
        case .add: return lhs + rhs
        case .subtract: return lhs - rhs
        case .multiply: return lhs * rhs
        }
    }

    public var text: String { "\(lhs) \(operation.symbol) \(rhs)" }
    public var spokenText: String { "\(lhs) \(operation.spoken) \(rhs)" }

    /// Höchstens so viele Ziffern kann eine Antwort haben (für das Eingabefeld).
    public static let maxAnswerDigits = 3

    public func isCorrect(_ input: String) -> Bool {
        Int(input.trimmingCharacters(in: .whitespaces)) == answer
    }

    public static func make(_ difficulty: Difficulty) -> MathProblem {
        var rng = SystemRandomNumberGenerator()
        return make(difficulty, using: &rng)
    }

    /// Erzeugt eine Aufgabe. Zu einfache Aufgaben (mit 0 oder 1) gibt es nicht.
    public static func make<G: RandomNumberGenerator>(_ difficulty: Difficulty, using rng: inout G) -> MathProblem {
        switch difficulty {
        case .easy:
            let a = Int.random(in: 2...18, using: &rng)
            let b = Int.random(in: 2...(20 - a), using: &rng)
            return MathProblem(lhs: a, rhs: b, operation: .add)
        case .medium:
            if Bool.random(using: &rng) {
                let a = Int.random(in: 5...45, using: &rng)
                let b = Int.random(in: 2...(50 - a), using: &rng)
                return MathProblem(lhs: a, rhs: b, operation: .add)
            } else {
                let a = Int.random(in: 10...50, using: &rng)
                let b = Int.random(in: 2...(a - 2), using: &rng)
                return MathProblem(lhs: a, rhs: b, operation: .subtract)
            }
        case .hard:
            let a = Int.random(in: 2...12, using: &rng)
            let b = Int.random(in: 2...12, using: &rng)
            return MathProblem(lhs: a, rhs: b, operation: .multiply)
        }
    }
}

public extension Difficulty {
    /// Eine Stufe leichter (bleibt bei „leicht“).
    var easier: Difficulty {
        switch self {
        case .easy, .medium: return .easy
        case .hard: return .medium
        }
    }
}

public extension WakeLevel {
    /// Anzahl der Missionen pro Weckvorgang.
    var missionCount: Int {
        switch self {
        case .gentle: return 1
        case .normal: return 2
        case .hard: return 3
        }
    }

    /// Startschwierigkeit der Missionen.
    var startDifficulty: Difficulty {
        switch self {
        case .gentle: return .easy
        case .normal: return .medium
        case .hard: return .hard
        }
    }
}

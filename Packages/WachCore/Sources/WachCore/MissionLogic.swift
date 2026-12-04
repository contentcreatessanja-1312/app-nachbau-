import Foundation

// Reine Logik der Missionen (Spec 7). Sensoren und Kamera liefern nur Messwerte;
// die Entscheidung „geschafft oder nicht“ fällt hier und ist getestet.

/// Zählt Schüttelbewegungen aus Beschleunigungswerten (in g, ohne Schwerkraftanteil).
public struct ShakeCounter: Equatable, Sendable {
    public static let target = 30
    /// Ab dieser Stärke zählt eine Bewegung.
    public var threshold: Double = 1.4
    /// Mindestabstand zwischen zwei Zählungen, damit ein Schütteln nicht doppelt zählt.
    public var debounce: TimeInterval = 0.18

    public private(set) var count = 0
    private var lastCount: TimeInterval = -.infinity
    private var armed = true

    public init() {}

    public var isDone: Bool { count >= Self.target }
    public var progress: Double { min(1, Double(count) / Double(Self.target)) }

    /// - Returns: `true`, wenn diese Messung eine neue Bewegung gezählt hat.
    @discardableResult
    public mutating func add(x: Double, y: Double, z: Double, at time: TimeInterval) -> Bool {
        let magnitude = (x * x + y * y + z * z).squareRoot()
        if magnitude < threshold * 0.5 { armed = true }
        guard armed, magnitude >= threshold, time - lastCount >= debounce, !isDone else { return false }
        count += 1
        lastCount = time
        armed = false
        return true
    }

    /// Barrierefreie Alternative: Tippen auf den großen Button zählt (10 statt 30).
    public static let alternativeTarget = 10
}

/// Memory: Paare finden (Spec 7: 6 Karten, 3 Paare; Alternative 4 Karten, 2 Paare; 90 Sekunden).
public struct MemoryGame: Equatable, Sendable {
    public static let timeLimit: TimeInterval = 90
    public static let symbols = ["sun.max.fill", "moon.fill", "star.fill", "cloud.fill", "bolt.fill", "leaf.fill"]

    public struct Card: Equatable, Sendable, Identifiable {
        public let id: Int
        public let symbol: String
        public var isFaceUp = false
        public var isMatched = false
    }

    public enum FlipResult: Equatable, Sendable { case ignored, first, match, mismatch }

    public private(set) var cards: [Card]
    /// Zwei aufgedeckte, nicht passende Karten, die beim nächsten Zug verdeckt werden.
    public private(set) var pendingMismatch: [Int] = []
    public private(set) var moves = 0

    public init(pairs: Int) {
        var rng = SystemRandomNumberGenerator()
        self.init(pairs: pairs, using: &rng)
    }

    public init<G: RandomNumberGenerator>(pairs: Int, using rng: inout G) {
        let chosen = Array(Self.symbols.shuffled(using: &rng).prefix(max(1, min(pairs, Self.symbols.count))))
        let deck = (chosen + chosen).shuffled(using: &rng)
        cards = deck.enumerated().map { Card(id: $0.offset, symbol: $0.element) }
    }

    public var isDone: Bool { cards.allSatisfy(\.isMatched) }

    public mutating func flip(_ id: Int) -> FlipResult {
        guard let index = cards.firstIndex(where: { $0.id == id }),
              !cards[index].isFaceUp, !cards[index].isMatched else { return .ignored }
        // Offene Fehlversuche zuerst wieder umdrehen.
        for i in pendingMismatch { cards[i].isFaceUp = false }
        pendingMismatch = []

        cards[index].isFaceUp = true
        let open = cards.indices.filter { cards[$0].isFaceUp && !cards[$0].isMatched }
        guard open.count == 2 else { return .first }
        moves += 1
        if cards[open[0]].symbol == cards[open[1]].symbol {
            cards[open[0]].isMatched = true
            cards[open[1]].isMatched = true
            return .match
        }
        pendingMismatch = open
        return .mismatch
    }

    public mutating func hideMismatch() {
        for i in pendingMismatch { cards[i].isFaceUp = false }
        pendingMismatch = []
    }
}

/// Foto-Aufgaben mit lokaler Farb- und Helligkeitsanalyse (Spec 7, kein Upload).
public enum PhotoTask: String, CaseIterable, Codable, Sendable {
    case somethingGreen, toothbrush, light

    public enum Verdict: Equatable, Sendable {
        case passed
        case failed
        /// Analyse unsicher: Nutzer bestätigt selbst.
        case askUser
    }

    /// Bewertet ein verkleinertes Bild (RGB 0…255, zeilenweise).
    public func evaluate(_ analysis: PhotoAnalysis, labels: [String: Double] = [:]) -> Verdict {
        switch self {
        case .somethingGreen:
            if analysis.greenFraction >= 0.12 { return .passed }
            return analysis.greenFraction >= 0.05 ? .askUser : .failed
        case .light:
            if analysis.meanLuminance >= 0.55 || analysis.brightPixelFraction >= 0.08 { return .passed }
            return analysis.meanLuminance >= 0.35 ? .askUser : .failed
        case .toothbrush:
            let confidence = labels.first { $0.key.lowercased().contains("toothbrush") }?.value ?? 0
            if confidence >= 0.3 { return .passed }
            // Objekterkennung unsicher: Ein dunkles oder leeres Foto zählt nicht, sonst fragt die App nach.
            return analysis.meanLuminance < 0.08 || analysis.contrast < 0.04 ? .failed : .askUser
        }
    }
}

public struct PhotoAnalysis: Equatable, Sendable {
    /// Anteil deutlich grüner Pixel.
    public var greenFraction: Double
    /// Mittlere Helligkeit 0…1.
    public var meanLuminance: Double
    /// Anteil sehr heller Pixel (Lichtquelle im Bild).
    public var brightPixelFraction: Double
    /// Standardabweichung der Helligkeit (0 = einfarbig, z. B. abgedeckte Kamera).
    public var contrast: Double

    public init(greenFraction: Double, meanLuminance: Double, brightPixelFraction: Double, contrast: Double) {
        self.greenFraction = greenFraction
        self.meanLuminance = meanLuminance
        self.brightPixelFraction = brightPixelFraction
        self.contrast = contrast
    }

    /// Analysiert RGBA- oder RGB-Pixel (8 Bit je Kanal).
    public static func analyze(pixels: [UInt8], bytesPerPixel: Int) -> PhotoAnalysis {
        let count = pixels.count / max(bytesPerPixel, 3)
        guard count > 0 else { return PhotoAnalysis(greenFraction: 0, meanLuminance: 0, brightPixelFraction: 0, contrast: 0) }
        var green = 0, bright = 0
        var sum = 0.0, sumSquares = 0.0
        for i in 0..<count {
            let o = i * bytesPerPixel
            let r = Double(pixels[o]), g = Double(pixels[o + 1]), b = Double(pixels[o + 2])
            let luminance = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255
            sum += luminance
            sumSquares += luminance * luminance
            if luminance > 0.92 { bright += 1 }
            // Grün: Grünkanal klar vorne und nicht zu dunkel.
            if g > 60, g > r * 1.15, g > b * 1.15 { green += 1 }
        }
        let mean = sum / Double(count)
        let variance = max(0, sumSquares / Double(count) - mean * mean)
        return PhotoAnalysis(greenFraction: Double(green) / Double(count), meanLuminance: mean,
                             brightPixelFraction: Double(bright) / Double(count), contrast: variance.squareRoot())
    }
}

/// Bewegungs-Check (Spec 7): 20 Schritte, Fallback 30 Sekunden auf der Stelle treten.
public struct ActivityMeter: Equatable, Sendable {
    public static let stepTarget = 20
    public static let activeSecondsTarget: TimeInterval = 30
    /// Mindeststärke der Bewegung (g, ohne Schwerkraft), damit eine Sekunde als aktiv zählt.
    public var threshold: Double = 0.25

    public private(set) var activeSeconds: TimeInterval = 0
    private var lastSample: TimeInterval?

    public init() {}

    public var progress: Double { min(1, activeSeconds / Self.activeSecondsTarget) }
    public var isDone: Bool { activeSeconds >= Self.activeSecondsTarget }

    /// Neue Messung. Nur Zeit mit Bewegung zählt; Pausen werden nicht mitgezählt.
    public mutating func add(magnitude: Double, at time: TimeInterval) {
        defer { lastSample = time }
        guard let last = lastSample else { return }
        let delta = min(max(0, time - last), 0.5)
        if magnitude >= threshold { activeSeconds += delta }
    }
}

/// Mission „Code eingeben“ (Spec 7): vierstelliger Code im Bad oder in der Küche.
public enum WakeCode {
    public static let length = 4

    public static func isValid(_ code: String) -> Bool {
        code.count == length && code.allSatisfy(\.isNumber)
    }
}

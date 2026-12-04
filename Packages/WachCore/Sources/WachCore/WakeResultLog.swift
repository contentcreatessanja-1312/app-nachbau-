import Foundation

/// Lokales Protokoll der Weckergebnisse (kein Upload).
public struct WakeResultLog: Codable, Equatable, Sendable {
    public private(set) var results: [WakeResult]

    /// So lange werden Ergebnisse behalten.
    public static let retention: TimeInterval = 400 * 86_400

    public init(results: [WakeResult] = []) {
        self.results = results.sorted { $0.date < $1.date }
    }

    /// Fügt ein Ergebnis hinzu. Pro Alarm und Weckzeit gibt es genau ein Ergebnis; ein neueres ersetzt ein älteres.
    public mutating func record(_ result: WakeResult, now: Date = Date()) {
        results.removeAll { $0.alarmID == result.alarmID && abs($0.date.timeIntervalSince(result.date)) < 1 }
        results.append(result)
        results.sort { $0.date < $1.date }
        let cutoff = now.addingTimeInterval(-Self.retention)
        results.removeAll { $0.date < cutoff }
    }

    /// Letztes erfolgreiches Ergebnis an einem früheren Tag.
    public func previousSuccess(before result: WakeResult, calendar: Calendar = .current) -> WakeResult? {
        results.last { $0.succeeded && $0.id != result.id && $0.date < result.date
            && !calendar.isDate($0.date, inSameDayAs: result.date) }
    }

    public enum Comparison: Equatable, Sendable {
        /// So viele ganze Minuten schneller als beim Vergleichstag.
        case faster(minutes: Int, yesterday: Bool)
        case slower(minutes: Int, yesterday: Bool)
        case same(yesterday: Bool)
    }

    /// Vergleich der Zeit vom Klingeln bis wach mit dem letzten erfolgreichen Tag.
    public func comparison(for result: WakeResult, calendar: Calendar = .current) -> Comparison? {
        guard result.succeeded, let previous = previousSuccess(before: result, calendar: calendar) else { return nil }
        let yesterday = calendar.date(byAdding: .day, value: -1, to: result.date)
            .map { calendar.isDate(previous.date, inSameDayAs: $0) } ?? false
        let delta = Int(((previous.duration - result.duration) / 60).rounded())
        if delta > 0 { return .faster(minutes: delta, yesterday: yesterday) }
        if delta < 0 { return .slower(minutes: -delta, yesterday: yesterday) }
        return .same(yesterday: yesterday)
    }
}

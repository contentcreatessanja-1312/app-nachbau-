import Foundation

/// Kennzahlen für Home und Insights (Spec 5.3 und 5.8). Keine medizinischen Aussagen.
public struct WakeStats: Equatable, Sendable {
    public struct Hits: Equatable, Sendable {
        /// Tage mit erfolgreichem Wecken.
        public var succeeded: Int
        /// Tage mit mindestens einem Weckvorgang.
        public var total: Int
        public var rate: Double? { total == 0 ? nil : Double(succeeded) / Double(total) }
    }

    public var last7: Hits
    public var last30: Hits
    /// Anteil der Weckvorgänge (30 Tage) mit bestandener Wach-Bestätigung.
    public var verifiedRate: Double?
    public var bestMission: MissionType?
    /// Durchschnittliche Zeit vom Klingeln bis zum Ende der Mission (30 Tage, nur erfolgreiche).
    public var averageDuration: TimeInterval?
    /// Aufeinanderfolgende Tage mit erfolgreichem Wecken bis heute (oder gestern).
    public var streak: Int

    public static func compute(_ results: [WakeResult], now: Date, calendar: Calendar = .current) -> WakeStats {
        let today = calendar.startOfDay(for: now)
        func window(_ days: Int) -> [WakeResult] {
            guard let start = calendar.date(byAdding: .day, value: -(days - 1), to: today) else { return [] }
            return results.filter { $0.date >= start && $0.date <= now }
        }
        func hits(_ list: [WakeResult]) -> Hits {
            let byDay = Dictionary(grouping: list) { calendar.startOfDay(for: $0.date) }
            return Hits(succeeded: byDay.values.filter { $0.contains(where: \.succeeded) }.count, total: byDay.count)
        }

        let month = window(30)
        let succeeded = month.filter(\.succeeded)
        let verifiedCount = Double(month.filter { $0.verifiedAt != nil }.count)
        let verifiedRate: Double? = month.isEmpty ? nil : verifiedCount / Double(month.count)
        let totalDuration: TimeInterval = succeeded.map(\.duration).reduce(0, +)
        let average: TimeInterval? = succeeded.isEmpty ? nil : totalDuration / Double(succeeded.count)

        // Beste Mission: höchste Erfolgsquote bei mindestens zwei Einsätzen, dann weniger Versuche.
        struct Score {
            let type: MissionType
            let rate: Double
            let attempts: Double
        }
        let byMission = Dictionary(grouping: month, by: \.missionType)
        var scores: [Score] = []
        for (type, list) in byMission where list.count >= 2 {
            let total = Double(list.count)
            let wins = Double(list.filter(\.succeeded).count)
            let tries = Double(list.map(\.attempts).reduce(0, +))
            scores.append(Score(type: type, rate: wins / total, attempts: tries / total))
        }
        scores.sort { lhs, rhs in
            if lhs.rate != rhs.rate { return lhs.rate > rhs.rate }
            if lhs.attempts != rhs.attempts { return lhs.attempts < rhs.attempts }
            return lhs.type.rawValue < rhs.type.rawValue
        }
        let best = scores.first?.type

        // Streak: Tage mit Erfolg ohne Lücke. Heute ohne Ergebnis unterbricht nicht.
        let successDays = Set(results.filter(\.succeeded).map { calendar.startOfDay(for: $0.date) })
        let failDays = Set(results.filter { !$0.succeeded }.map { calendar.startOfDay(for: $0.date) })
            .subtracting(successDays)
        var streak = 0
        var day = successDays.contains(today) || failDays.contains(today)
            ? today : (calendar.date(byAdding: .day, value: -1, to: today) ?? today)
        while successDays.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }

        return WakeStats(last7: hits(window(7)), last30: hits(month), verifiedRate: verifiedRate,
                         bestMission: best, averageDuration: average, streak: streak)
    }
}

public extension WakeResultLog {
    /// CSV-Export (Spec 5.8). Datum im ISO-8601-Format, Dauer in Sekunden.
    func csv() -> String {
        let formatter = ISO8601DateFormatter()
        var lines = ["date,alarm_id,mission,attempts,duration_seconds,succeeded,verified_at"]
        for r in results {
            lines.append([formatter.string(from: r.date), r.alarmID.uuidString, r.missionType.rawValue,
                          String(r.attempts), String(Int(r.duration.rounded())), r.succeeded ? "1" : "0",
                          r.verifiedAt.map { formatter.string(from: $0) } ?? ""].joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Markiert ein Ergebnis als wach bestätigt.
    mutating func markVerified(alarmID: UUID, occurrence: Date, at date: Date) {
        guard let old = results.last(where: { $0.alarmID == alarmID && abs($0.date.timeIntervalSince(occurrence)) < 1 }) else { return }
        record(WakeResult(id: old.id, alarmID: old.alarmID, date: old.date, missionType: old.missionType,
                          attempts: old.attempts, duration: old.duration, succeeded: old.succeeded, verifiedAt: date),
               now: date)
    }

    func hasResult(alarmID: UUID, occurrence: Date) -> Bool {
        results.contains { $0.alarmID == alarmID && abs($0.date.timeIntervalSince(occurrence)) < 1 }
    }
}

/// Wer was nutzen darf (Spec 5.9 und 14).
///
/// Bis zum Auslöser der Paywall (drei erfolgreiche Weckvorgänge, frühestens 72 Stunden nach der
/// Installation) ist alles frei: Der Nutzer soll das Produkt erleben, bevor er zahlt. Danach gilt
/// ohne Plus der kostenlose Umfang. Bestehende Alarme werden nie automatisch ausgeschaltet.
public struct AccessPolicy: Equatable, Sendable {
    public static let wakesBeforePaywall = 3
    public static let paywallDelay: TimeInterval = 72 * 3600
    public static let freeAlarmLimit = 1

    public var isPremium: Bool
    public var successfulWakes: Int
    public var installDate: Date
    public var now: Date

    public init(isPremium: Bool, successfulWakes: Int, installDate: Date, now: Date) {
        self.isPremium = isPremium
        self.successfulWakes = successfulWakes
        self.installDate = installDate
        self.now = now
    }

    public var introEnded: Bool {
        successfulWakes >= Self.wakesBeforePaywall && now >= installDate.addingTimeInterval(Self.paywallDelay)
    }

    public var hasFullAccess: Bool { isPremium || !introEnded }

    public func shouldShowPaywall(alreadyShown: Bool) -> Bool { !isPremium && introEnded && !alreadyShown }

    public var allowedMissions: Set<MissionType> {
        hasFullAccess ? Set(MissionCatalog.types) : MissionCatalog.freeTypes
    }

    /// `nil` = unbegrenzt.
    public var maxEnabledAlarms: Int? { hasFullAccess ? nil : Self.freeAlarmLimit }
    public var partnerModeAvailable: Bool { hasFullAccess }
    public var verificationAvailable: Bool { hasFullAccess }
    public var routineAvailable: Bool { hasFullAccess }
}

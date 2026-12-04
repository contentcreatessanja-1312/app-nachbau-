import Foundation

/// Eingebaute Missionen mit Startwerten (Spec 7 und 8).
public enum MissionCatalog {
    /// Missionen der Version 1.0 in Anzeigereihenfolge.
    public static let types: [MissionType] = [.math, .shake, .memory, .photo, .steps, .toothbrush, .light, .code]

    /// Kostenlos nutzbar, wenn kein Plus aktiv ist (Spec 14: drei Missionen).
    public static let freeTypes: Set<MissionType> = [.math, .shake, .memory]

    public static func defaultMission(_ type: MissionType) -> Mission {
        Mission(id: type.builtInID, type: type, title: type.rawValue, subtitle: "",
                difficulty: .medium, priority: MissionEngine.startPriority, isEnabled: true)
    }

    public static var defaults: [Mission] { types.map(defaultMission) }

    /// Ergänzt fehlende eingebaute Missionen (z. B. nach einem Update) und behält Einstellungen bei.
    public static func merged(_ stored: [Mission]) -> [Mission] {
        types.map { type in stored.first { $0.type == type } ?? defaultMission(type) }
    }
}

/// Wählt Missionen abwechslungsreich aus und lernt aus den Ergebnissen (Spec 8).
public enum MissionEngine {
    public static let startPriority = 50
    public static let minimumActive = 3
    public static let priorityRange = 0...100

    public enum Feedback: String, Codable, Sendable { case tooEasy, justRight, tooHard }

    /// Passt die Priorität nach einem Weckvorgang an.
    public static func learn(_ mission: inout Mission, attempts: Int, succeeded: Bool, at date: Date) {
        mission.lastUsedAt = date
        guard succeeded else { return }
        if attempts <= 1 { mission.priority -= 5 } else if attempts > 2 { mission.priority += 10 }
        mission.priority = clamp(mission.priority)
    }

    public static func apply(_ feedback: Feedback, to mission: inout Mission) {
        switch feedback {
        case .tooEasy: mission.priority += 15
        case .justRight: break
        case .tooHard: mission.priority -= 15
        }
        mission.priority = clamp(mission.priority)
    }

    /// Darf diese Mission ausgeschaltet werden? Mindestens drei bleiben aktiv.
    public static func canDisable(_ type: MissionType, in missions: [Mission]) -> Bool {
        let active = missions.filter(\.isEnabled)
        return !active.contains { $0.type == type } || active.count > minimumActive
    }

    /// Gewicht für die Zufallsauswahl. Unter 20 seltener, über 80 häufiger.
    static func weight(priority: Int, isRecent: Bool) -> Double {
        var w = Double(max(priority, 1))
        if priority < 20 { w *= 0.5 }
        if priority > 80 { w *= 1.5 }
        if isRecent { w *= 0.25 }
        return w
    }

    /// Wählt `count` Missionen für einen Weckvorgang.
    ///
    /// - Parameters:
    ///   - missions: alle Missionen mit Priorität, Status und letzter Nutzung.
    ///   - allowed: Missionen, die der Alarm erlaubt und die verfügbar sind (Abo, Gerät).
    ///   - recent: zuletzt verwendete Missionstypen, neueste zuerst.
    /// Ausgeschaltete Missionen werden nie gewählt. Bleibt nichts übrig, wird Rechnen genommen,
    /// weil Rechnen auf jedem Gerät ohne Berechtigung funktioniert.
    public static func select<G: RandomNumberGenerator>(count: Int, from missions: [Mission],
                                                       allowed: Set<MissionType>, recent: [MissionType],
                                                       using rng: inout G) -> [MissionType] {
        guard count > 0 else { return [] }
        var pool = missions.filter { $0.isEnabled && allowed.contains($0.type) }
        if pool.isEmpty { return Array(repeating: .math, count: count) }

        let recentSet = Set(recent.prefix(3))
        // 1.–3.: nach Priorität sortieren, die letzten drei nach hinten, bei Gleichstand länger unbenutzt zuerst.
        pool.sort { a, b in
            let ra = recentSet.contains(a.type), rb = recentSet.contains(b.type)
            if ra != rb { return !ra }
            if a.priority != b.priority { return a.priority > b.priority }
            return (a.lastUsedAt ?? .distantPast) < (b.lastUsedAt ?? .distantPast)
        }

        var result: [MissionType] = []
        var available = pool
        while result.count < count {
            if available.isEmpty { available = pool }
            let weights = available.map { weight(priority: $0.priority, isRecent: recentSet.contains($0.type)) }
            let total = weights.reduce(0, +)
            var pick = Double.random(in: 0..<total, using: &rng)
            var index = 0
            for (i, w) in weights.enumerated() {
                if pick < w { index = i; break }
                pick -= w
                index = i
            }
            result.append(available[index].type)
            available.remove(at: index)
        }
        return result
    }

    public static func select(count: Int, from missions: [Mission], allowed: Set<MissionType>,
                              recent: [MissionType]) -> [MissionType] {
        var rng = SystemRandomNumberGenerator()
        return select(count: count, from: missions, allowed: allowed, recent: recent, using: &rng)
    }

    private static func clamp(_ value: Int) -> Int {
        min(max(value, priorityRange.lowerBound), priorityRange.upperBound)
    }
}

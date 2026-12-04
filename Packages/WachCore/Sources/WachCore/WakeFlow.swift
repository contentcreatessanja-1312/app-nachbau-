import Foundation

/// Ablauf eines Weckvorgangs ab dem Klingeln (Spec 5.7 und 12).
///
/// Reine Logik ohne UI und ohne Uhr: Zeitpunkte kommen von außen, damit sich alles testen lässt.
/// Der Ablauf endet nur auf zwei Wegen: alle Missionen geschafft (`completed`) oder Notausstieg (`aborted`).
public struct WakeFlow: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        /// Aktive Mission (0-basiert).
        case mission(index: Int)
        case completed
        case aborted
    }

    public enum Event: Equatable, Sendable {
        case answered(correct: Bool)
        /// Die Mission lief länger als `missionTimeLimit` ohne Lösung.
        case timedOut
        /// Notausstieg (5 Sekunden gehalten).
        case emergencyExit
    }

    public enum Effect: Equatable, Sendable {
        /// Falsche Antwort oder Zeit abgelaufen. `simplified`: Mission wird ab jetzt leichter, Alarm lauter.
        case failed(simplified: Bool)
        /// Mission geschafft, die nächste beginnt.
        case nextMission
        case completed
        case aborted
        /// Ereignis kam nach dem Ende und wurde ignoriert.
        case ignored
    }

    public static let missionTimeLimit: TimeInterval = 60
    public static let failuresBeforeEasier = 3

    public let missionCount: Int
    /// Zeitlimit der aktuellen Mission (Rechnen 60 s, Memory 90 s, Kamera- und Bewegungsmissionen länger).
    public var timeLimit: TimeInterval = WakeFlow.missionTimeLimit
    public let missionType: MissionType
    public let ringStartedAt: Date
    public private(set) var phase: Phase
    public private(set) var difficulty: Difficulty
    /// Fehlversuche in der aktuellen Mission (wird beim Vereinfachen zurückgesetzt).
    public private(set) var failuresInMission = 0
    /// Alle Versuche: Antworten und abgelaufene Zeit.
    public private(set) var attempts = 0
    /// Nach drei Fehlversuchen klingelt der Alarm ab dann laut.
    public private(set) var isEscalated = false
    public private(set) var missionStartedAt: Date
    public private(set) var finishedAt: Date?

    public init(wakeLevel: WakeLevel, missionType: MissionType = .math, ringStartedAt: Date, missionCount: Int? = nil) {
        self.missionCount = max(1, missionCount ?? wakeLevel.missionCount)
        self.missionType = missionType
        self.ringStartedAt = ringStartedAt
        phase = .mission(index: 0)
        difficulty = wakeLevel.startDifficulty
        missionStartedAt = ringStartedAt
    }

    public var isFinished: Bool { phase == .completed || phase == .aborted }

    public var missionIndex: Int? {
        if case .mission(let index) = phase { return index }
        return nil
    }

    /// Sekunden bis zum Ablauf der aktuellen Mission.
    public func remainingTime(at now: Date) -> TimeInterval {
        max(0, timeLimit - now.timeIntervalSince(missionStartedAt))
    }

    @discardableResult
    /// Startet die aktuelle Mission neu (z. B. Wechsel zur barrierefreien Alternative), ohne Fehlversuch.
    public mutating func restartMissionTimer(at now: Date) {
        missionStartedAt = now
    }

    public mutating func handle(_ event: Event, at now: Date) -> Effect {
        guard case .mission(let index) = phase else { return .ignored }

        switch event {
        case .emergencyExit:
            phase = .aborted
            finishedAt = now
            return .aborted

        case .answered(correct: true):
            attempts += 1
            failuresInMission = 0
            if index + 1 >= missionCount {
                phase = .completed
                finishedAt = now
                return .completed
            }
            phase = .mission(index: index + 1)
            missionStartedAt = now
            return .nextMission

        case .answered(correct: false), .timedOut:
            attempts += 1
            failuresInMission += 1
            if event == .timedOut { missionStartedAt = now }
            if failuresInMission >= Self.failuresBeforeEasier {
                failuresInMission = 0
                difficulty = difficulty.easier
                isEscalated = true
                missionStartedAt = now
                return .failed(simplified: true)
            }
            return .failed(simplified: false)
        }
    }

    /// Ergebnis zum Speichern. `date` ist die geplante Weckzeit, `duration` die Zeit vom Klingeln bis zum Ende.
    public func result(alarmID: UUID, occurrence: Date) -> WakeResult? {
        guard let finishedAt else { return nil }
        return WakeResult(alarmID: alarmID,
                          date: occurrence,
                          missionType: missionType,
                          attempts: attempts,
                          duration: max(0, finishedAt.timeIntervalSince(occurrence)),
                          succeeded: phase == .completed)
    }
}

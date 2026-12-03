import Foundation

public struct ReconciliationResult: Equatable, Sendable {
    /// Termine, die beim System fehlen und neu geplant werden.
    public var toSchedule: [PlannedFire]
    /// Termine, die beim System liegen, aber nicht mehr zum Plan gehören.
    public var toRemove: [String]
    /// Teilmenge von `toSchedule`: Termine, die wir schon einmal geplant hatten und die
    /// das System verloren hat. Darüber wird der Nutzer informiert.
    public var vanished: [PlannedFire]

    public var isInSync: Bool { toSchedule.isEmpty && toRemove.isEmpty }
}

/// Vergleicht den Soll-Plan mit dem, was beim System tatsächlich geplant ist.
/// So kann ein Alarm nie nur im Speicher existieren und nie doppelt geplant werden.
public enum AlarmReconciler {
    public static func reconcile(plan: [PlannedFire],
                                 pending: Set<String>,
                                 previouslyScheduled: Set<String>) -> ReconciliationResult {
        let planned = Set(plan.map(\.identifier))
        let toSchedule = plan.filter { !pending.contains($0.identifier) }
        let vanished = toSchedule.filter { previouslyScheduled.contains($0.identifier) }
        let toRemove = pending
            .filter { $0.hasPrefix(PlannedFire.identifierPrefix) && !planned.contains($0) }
            .sorted()
        return ReconciliationResult(toSchedule: toSchedule, toRemove: toRemove, vanished: vanished)
    }
}

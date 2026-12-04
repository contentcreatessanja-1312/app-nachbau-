import Foundation
import WachCore

extension WakeLevel {
    var title: String {
        switch self {
        case .gentle: return "Sanft"
        case .normal: return "Normal"
        case .hard: return "Hartnäckig"
        }
    }

    var subtitle: String {
        switch self {
        case .gentle: return "Leiser Start, eine einfache Mission."
        case .normal: return "Klarer Alarm, zwei Missionen."
        case .hard: return "Lauter Alarm, drei Missionen, kein einfaches Entkommen."
        }
    }
}

extension PartnerMode {
    var title: String {
        switch self {
        case .off: return "Aus"
        case .vibration: return "Vibration"
        case .headphones: return "Kopfhörer"
        case .watch: return "Watch"
        }
    }
}

extension RepeatPreset {
    var title: String {
        switch self {
        case .once: return "Einmal"
        case .daily: return "Täglich"
        case .weekdays: return "Werktags"
        case .weekend: return "Wochenende"
        case .custom: return "Eigene"
        }
    }
}

enum WachFormat {
    /// Wochentage in deutscher Reihenfolge (Montag zuerst), als Calendar-Weekday.
    static let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    static func weekdayShort(_ weekday: Int) -> String {
        ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"][(weekday - 1) % 7]
    }

    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    /// „Heute“, „Morgen“ oder „Fr., 5. Dez.“
    static func day(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "Heute" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
           calendar.isDate(date, inSameDayAs: tomorrow) { return "Morgen" }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    /// „Werktags“, „Mo, Mi, Fr“ oder „Einmalig · Morgen“.
    static func repeatSummary(_ alarm: Alarm) -> String {
        switch RepeatPreset(weekdays: alarm.weekdays) {
        case .once: return "Einmalig · \(day(alarm.time))"
        case .custom: return weekdayOrder.filter { alarm.weekdays.contains($0) }.map { weekdayShort($0) }.joined(separator: ", ")
        case let preset: return preset.title
        }
    }

    static func greeting(now: Date = Date()) -> String {
        switch Calendar.current.component(.hour, from: now) {
        case 5..<11: return "Guten Morgen"
        case 11..<17: return "Guten Tag"
        case 17..<22: return "Guten Abend"
        default: return "Gute Nacht"
        }
    }
}

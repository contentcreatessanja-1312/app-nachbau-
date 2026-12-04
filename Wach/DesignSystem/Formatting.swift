import Foundation
import WachCore

extension WakeLevel {
    var title: String {
        switch self {
        case .gentle: return tr("Sanft", "Gentle")
        case .normal: return tr("Normal", "Normal")
        case .hard: return tr("Hartnäckig", "Relentless")
        }
    }

    var subtitle: String {
        switch self {
        case .gentle: return tr("Leiser Start, eine einfache Mission.", "Quiet start, one easy mission.")
        case .normal: return tr("Klarer Alarm, zwei Missionen.", "Clear alarm, two missions.")
        case .hard: return tr("Lauter Alarm, drei Missionen, kein einfaches Entkommen.",
                              "Loud alarm, three missions, no easy way out.")
        }
    }
}

extension PartnerMode {
    var title: String {
        switch self {
        case .off: return tr("Aus", "Off")
        case .vibration: return tr("Vibration", "Vibration")
        case .headphones: return tr("Kopfhörer", "Headphones")
        case .watch: return tr("Watch", "Watch")
        }
    }

    var hint: String {
        switch self {
        case .off: return tr("Der Alarm klingelt über den Lautsprecher.", "The alarm plays through the speaker.")
        case .vibration: return tr("Nur Vibration, kein Ton. Dein Partner bleibt liegen.",
                                   "Vibration only, no sound. Your partner keeps sleeping.")
        case .headphones: return tr("Ton über deine Kopfhörer. Ohne Kopfhörer vibriert das iPhone.",
                                    "Sound through your headphones. Without headphones, your iPhone vibrates.")
        case .watch: return tr("Die Watch weckt dich am Handgelenk. Ohne Watch: Kopfhörer, sonst Vibration.",
                               "Your Watch wakes you on the wrist. Without it: headphones, then vibration.")
        }
    }
}

extension PartnerRoute {
    var title: String {
        switch self {
        case .speaker: return tr("Lautsprecher", "Speaker")
        case .watch: return tr("Apple Watch", "Apple Watch")
        case .headphones: return tr("Kopfhörer", "Headphones")
        case .vibration: return tr("Nur Vibration", "Vibration only")
        case .quietTone: return tr("Sehr leiser Ton", "Very quiet tone")
        }
    }
}

extension MissionType {
    var title: String {
        switch self {
        case .math: return tr("Rechnen", "Math")
        case .shake: return tr("Schütteln", "Shake")
        case .memory: return tr("Memory", "Memory")
        case .photo: return tr("Foto", "Photo")
        case .steps: return tr("Bewegungs-Check", "Movement check")
        case .toothbrush: return tr("Zahnbürsten-Scan", "Toothbrush scan")
        case .light: return tr("Licht an", "Lights on")
        case .code: return tr("Code eingeben", "Enter code")
        }
    }

    var subtitle: String {
        switch self {
        case .math: return tr("Löse Rechenaufgaben.", "Solve math problems.")
        case .shake: return tr("Schüttle dein iPhone 30-mal.", "Shake your iPhone 30 times.")
        case .memory: return tr("Finde alle Paare.", "Find all pairs.")
        case .photo: return tr("Fotografiere etwas Bestimmtes.", "Take a photo of something specific.")
        case .steps: return tr("Geh 20 Schritte.", "Walk 20 steps.")
        case .toothbrush: return tr("Fotografiere deine Zahnbürste.", "Take a photo of your toothbrush.")
        case .light: return tr("Mach das Licht an.", "Turn on the lights.")
        case .code: return tr("Gib den Code aus Bad oder Küche ein.", "Enter the code from your bathroom or kitchen.")
        }
    }

    var symbol: String {
        switch self {
        case .math: return "plus.forwardslash.minus"
        case .shake: return "iphone.radiowaves.left.and.right"
        case .memory: return "square.grid.2x2.fill"
        case .photo: return "camera.fill"
        case .steps: return "figure.walk"
        case .toothbrush: return "mouth.fill"
        case .light: return "lightbulb.fill"
        case .code: return "number"
        }
    }
}

extension RepeatPreset {
    var title: String {
        switch self {
        case .once: return tr("Einmal", "Once")
        case .daily: return tr("Täglich", "Daily")
        case .weekdays: return tr("Werktags", "Weekdays")
        case .weekend: return tr("Wochenende", "Weekend")
        case .custom: return tr("Eigene", "Custom")
        }
    }
}

enum WachFormat {
    /// Wochentage Montag zuerst, als Calendar-Weekday.
    static let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    static func weekdayShort(_ weekday: Int) -> String {
        let de = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
        let en = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
        return (L10n.isGerman ? de : en)[(weekday - 1) % 7]
    }

    static func weekdayName(_ weekday: Int) -> String {
        var calendar = Calendar.current
        calendar.locale = Locale.current
        return calendar.weekdaySymbols[(weekday - 1) % 7]
    }

    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    /// „Heute“, „Morgen“ oder „Fr., 5. Dez.“
    static func day(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return tr("Heute", "Today") }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
           calendar.isDate(date, inSameDayAs: tomorrow) { return tr("Morgen", "Tomorrow") }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    static func repeatSummary(_ alarm: Alarm) -> String {
        switch RepeatPreset(weekdays: alarm.weekdays) {
        case .once: return tr("Einmalig · \(day(alarm.time))", "Once · \(day(alarm.time))")
        case .custom: return weekdayOrder.filter { alarm.weekdays.contains($0) }.map { weekdayShort($0) }.joined(separator: ", ")
        case let preset: return preset.title
        }
    }

    static func greeting(now: Date = Date()) -> String {
        switch Calendar.current.component(.hour, from: now) {
        case 5..<11: return tr("Guten Morgen", "Good morning")
        case 11..<17: return tr("Guten Tag", "Good afternoon")
        case 17..<22: return tr("Guten Abend", "Good evening")
        default: return tr("Gute Nacht", "Good night")
        }
    }

    /// „7 Std. 42 Min.“ / „7 hr 42 min“. Angefangene Minuten zählen voll.
    static func duration(_ interval: TimeInterval) -> String {
        let minutes = Int((max(0, interval) / 60).rounded(.up))
        let h = minutes / 60, m = minutes % 60
        if L10n.isGerman {
            if h == 0 { return "\(m) Min." }
            return m == 0 ? "\(h) Std." : "\(h) Std. \(m) Min."
        }
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) hr" : "\(h) hr \(m) min"
    }

    /// „4:59“
    static func countdown(_ interval: TimeInterval) -> String {
        let seconds = Int(max(0, interval).rounded(.up))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    static func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }

    static func minutes(_ n: Int) -> String {
        trCount(n, "%d Minute", "%d Minuten", "%d minute", "%d minutes")
    }
}

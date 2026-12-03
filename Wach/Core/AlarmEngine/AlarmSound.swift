import Foundation
import WachCore

/// Mitgelieferte Weck-Töne (Dateien in Resources/Sounds, je max. 30 s für Benachrichtigungen).
struct AlarmSound: Identifiable, Hashable {
    let id: String
    let name: String
    let description: String

    static let all: [AlarmSound] = [
        AlarmSound(id: "wach_aufbruch", name: "Aufbruch", description: "Aufsteigender Klang, wird lauter"),
        AlarmSound(id: "wach_morgenlicht", name: "Morgenlicht", description: "Weich, langsam lauter"),
        AlarmSound(id: "wach_klar", name: "Klar", description: "Klassisches Piepen")
    ]

    /// Fast stille Datei: lässt das Gerät vibrieren, ohne hörbar zu klingeln (Partner-Modus „Vibration“).
    static let silentFileName = "wach_still.wav"

    static func named(_ id: String) -> AlarmSound {
        all.first { $0.id == id } ?? all[0]
    }

    /// Dateiname, den Benachrichtigung bzw. AlarmKit abspielen.
    static func fileName(for alarm: Alarm) -> String {
        alarm.partnerMode == .vibration ? silentFileName : "\(named(alarm.soundName).id).wav"
    }

    var url: URL? { Bundle.main.url(forResource: id, withExtension: "wav") }
}

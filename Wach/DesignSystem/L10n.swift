import Foundation

/// Zweisprachige Texte (Deutsch und Englisch, Spec 17).
///
/// Jeder Text steht direkt am Ort der Verwendung in beiden Sprachen. Das verhindert fehlende
/// Übersetzungen und vergessene Schlüssel. Die Sprache folgt der Systemeinstellung.
enum L10n {
    static var isGerman: Bool {
        (Locale.preferredLanguages.first ?? "de").hasPrefix("de")
    }
}

@inline(__always)
func tr(_ german: String, _ english: String) -> String {
    L10n.isGerman ? german : english
}

/// Deutsch/Englisch mit Mengenangabe („1 Minute“, „2 Minuten“).
func trCount(_ n: Int, _ deOne: String, _ deMany: String, _ enOne: String, _ enMany: String) -> String {
    let template = L10n.isGerman ? (n == 1 ? deOne : deMany) : (n == 1 ? enOne : enMany)
    return template.replacingOccurrences(of: "%d", with: String(n))
}

# Wach! — Der ehrliche Wecker

iOS-App (SwiftUI). Spezifikation: [`WACH_MASTER_SPEC.md`](WACH_MASTER_SPEC.md),
Abweichungen: [`DECISIONS.md`](DECISIONS.md), Design-Referenzen: [`design/`](design/).

## Stand

Spec 2.0, Phase 1 und 2:
- Designsystem (Farben, Typografie, Buttons, Karten, Chips, Fortschrittsbalken, StatCard, ToggleRow)
- Alarm-Engine: AlarmKit-Systemalarme (iOS 26+) mit Benachrichtigungs-Fallback, Backup-Kette (+5, +10 Min.),
  Selbstheilung (verlorene Termine, Neustart, Update), Zeitumstellung, Zeitzonen-Frage (Orts-/Heimatzeit),
  Partner-Modus (Vibration, Kopfhörer, Watch mit Fallback), sanftes Aufwachen
- Tabs Home und Alarme (Wischen: löschen, duplizieren), Alarm-Editor, Alarm-Check mit Test-Alarm, Weckscreen
- Browser-Prototyp zum Durchklicken: [`web/index.html`](web/index.html) (einfach im Browser öffnen)

## Bauen

Voraussetzungen: Mac mit Xcode 26 (für AlarmKit; Xcode 16 baut ohne AlarmKit) und
[XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
xcodegen generate
open Wach.xcodeproj
```

In Xcode unter *Signing & Capabilities* dein Team wählen und auf einem echten iPhone starten.
Falls dein (kostenloses) Team die Fähigkeit *Time Sensitive Notifications* nicht anbietet, entferne
die Zeile `com.apple.developer.usernotifications.time-sensitive` aus `project.yml` und führe
`xcodegen generate` erneut aus.

## Auf dem iPhone testen

1. App starten, Alarm anlegen, Berechtigungen erlauben (Wecker & Timer, Mitteilungen).
2. Home → *Alarm-Check* → *Test-Alarm in 1 Minute*.
3. iPhone sperren (gern auch stumm schalten) und warten.
4. Der Alarm klingelt. *Aufstehen* öffnet den Weckscreen, *Ich bin wach* beendet ihn.
   Wird er nur mit *Stopp* beendet, klingeln 5 und 10 Minuten später die Backup-Alarme.

## Tests

```sh
swift test --package-path Packages/WachCore
```

Die Tests decken Planung, Backup-Kette, Partner-Fallback, Heimatzeit, Nachklingeln, Zeitumstellung, Systemlimit, Abgleich und Validierung ab.
CI (`.github/workflows/ci.yml`) führt sie auf Linux und macOS aus und baut die App für den Simulator.

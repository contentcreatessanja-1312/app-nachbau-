# DECISIONS

Abweichungen und Präzisierungen gegenüber `WACH_MASTER_SPEC.md`. Neueste oben.

## Schritt 1 + 2: Projekt, Designsystem, Alarm-Engine

### AlarmKit als primärer Weckweg (ab iOS 26), Benachrichtigungen als Fallback
Die Spec sieht lokale Benachrichtigungen vor. Die klingeln aber höchstens 30 Sekunden, nicht im
Stumm-Modus und können von einem Fokus stummgeschaltet werden. Das widerspricht „Ein Alarm muss
klingeln“. Seit iOS 26 gibt es AlarmKit: Systemalarme wie beim Apple-Wecker, die Stumm-Modus und
Fokus durchbrechen und klingeln, bis man reagiert.
- iOS 26+ und erlaubt: Alarm, Backup → AlarmKit. Die stille Vorwarnung bleibt eine Benachrichtigung.
- iOS 17–25 oder AlarmKit verweigert: alles über Benachrichtigungen, mit `timeSensitive` und
  **Nachklingeln jede Minute** (4×) bis zum Backup, weil eine Benachrichtigung nur 30 s klingelt.
- Scheitert das Planen eines Systemalarms, wird sofort eine Benachrichtigung geplant (nie still scheitern).
- Mindest-iOS bleibt 17, damit die App auch auf älteren Geräten läuft.

### Backup-Alarm als „Mission-Wächter“
Den Systemalarm kann man auf dem Sperrbildschirm mit „Stopp“ beenden, ohne Mission. Deshalb bleibt
der Backup-Alarm (+5 Min.) geplant, bis im Weckscreen „Ich bin wach“ (ab Schritt 4: die Mission)
geschafft ist. Erst dann werden Backup und Nachklingeln dieses Morgens entfernt.

### Konkrete Termine statt wiederholender Trigger
Jeder Weckzeitpunkt wird als einzelner Termin geplant (rollierend 14 Tage, maximal 60 ausstehende
Benachrichtigungen wegen des iOS-Limits von 64). Nur so lässt sich das Backup eines einzelnen Morgens
gezielt entfernen. Folgen:
- Identifier sind deterministisch (`wach.<Alarm>.<Weckzeit>.<art><n>`), AlarmKit-IDs werden daraus
  abgeleitet. Keine Doppelten nach Update oder Neuplanung.
- Bei jedem Start, Vordergrund, jeder Änderung und jedem Uhrzeit-/Zeitzonenwechsel gleicht die App Soll
  und Ist ab, plant Verlorenes neu und informiert den Nutzer („… wurden neu geplant“).
- Wenn das Limit den Horizont verkürzt, erinnert eine Benachrichtigung 12 h vor dem letzten geplanten
  Alarm daran, die App zu öffnen.
- Zeitumstellung: nicht existierende Uhrzeiten (Frühjahr) klingeln zur nächsten gültigen Zeit,
  doppelte (Herbst) nur einmal. Abgedeckt durch Unit-Tests.

### Reine Logik in einem Swift-Package (`Packages/WachCore`)
Planung, Abgleich, Validierung und Modelle liegen in `WachCore`, ohne iOS-Abhängigkeiten. Das ist
schneller zu testen (`swift test`, auch auf Linux in CI). Systemnahe Teile (UserNotifications,
AlarmKit, AVFoundation) liegen wie in der Spec unter `Wach/Core/AlarmEngine`.

### `Alarm.time`
Bleibt wie in der Spec ein `Date`. Bei wiederholenden Alarmen zählen nur Stunde und Minute im
aktuellen Kalender, bei einmaligen ist es der exakte Zeitpunkt.

### Speicherung: JSON-Datei statt SwiftData
Alarme liegen als JSON in Application Support (atomar geschrieben, lesbar ab dem ersten Entsperren nach
einem Neustart). Einfacher und robuster als SwiftData für eine Handvoll Datensätze, keine Migrationen.
Eine unlesbare Datei wird nie überschrieben, sondern gesichert und gemeldet.
Für Missionen und Ergebnisse (Schritt 4/5) wird neu entschieden.

### Typografie in echten Punkten
Die pt-Angaben der Spec (Body 30–34 pt, Zahlen 120–160 pt) entsprechen den @2x-Pixeln der Mockups.
Umgerechnet: Body = `.body` (17 pt, Dynamic Type), große Uhrzeit 76 pt, Weckscreen-Uhr 96 pt,
Buttons 60 pt hoch.

### Projektdatei per XcodeGen
`project.yml` statt eingecheckter `.xcodeproj`, damit es keine Merge-Konflikte in der Projektdatei gibt.

### Noch nicht umgesetzt (laut Build-Reihenfolge später)
- Missionen, Notausstieg, Ergebnis-Speicherung (Schritt 4/5). Bis dahin beendet „Ich bin wach“ den Alarm.
  Neue Alarme bekommen die Rechen-Mission bereits als Standard zugewiesen (stabile IDs pro Missionstyp).
- Sanftes Aufwachen 30 Minuten vorher (Phase 1 des Weckflusses).
- StatCards und Morgenroutine im Home (brauchen Daten aus Schritt 4).
- Onboarding (Schritt 6). Bis dahin fragt die App beim ersten gespeicherten Alarm nach den Berechtigungen.
- Englische Lokalisierung. Texte sind vorerst deutsch im Code.
- Name im Gruß („Guten Abend, Alex“): Die App fragt keinen Namen ab (kein Konto), daher nur „Guten Abend“.
- Töne: 3 statt 8 (Aufbruch, Morgenlicht, Klar), selbst erzeugt, je 28 s. Weitere folgen.

# Wach! – Review-Briefing für eine externe Prüfung

Dieses Dokument erklärt die App vollständig und zeigt, was gebaut ist. Es ist für einen Reviewer
geschrieben, der den Code nicht sieht. Bitte prüfe alles auf Fehler, Risiken und
Verbesserungsmöglichkeiten. Die Fragen am Ende sind die wichtigsten.

Stand: 4. Dezember 2026, Branch `claude/new-session-bevk9o`, letzter grüner Build `1d192c0`.

---

## 1. Was die App ist

**Wach!** ist ein iPhone-Wecker (SwiftUI, iOS 17+, optimiert für iOS 26).

- **Leitsatz:** Nicht der Alarm ist das Produkt. Das tatsächliche Aufstehen ist das Produkt.
- **Positionierung:** Der einzige Wecker, der nur dich weckt – und fünf Minuten später prüft, ob du wirklich wach bist.
- **Markenversprechen:** Ich werde wach. Mein Partner nicht. Ich werde nicht abgezockt.
- **Nicht verhandelbar:** Ein Alarm muss klingeln. Ein Alarm darf niemals still scheitern. Keine Funktion darf die Zuverlässigkeit verschlechtern. Kein Konto, keine Cloud, kein Mikrofon.

**Zielgruppen:** Schweraufsteher (Snooze-Drücker), Partner, die den anderen nicht wecken wollen,
Schichtarbeiter, Menschen mit Morgenroutine, Menschen mit Hör-, Seh- oder Motorikeinschränkungen.

**Kernidee in einem Satz:** Der Alarm geht erst endgültig aus, wenn der Nutzer in der App eine
Aufgabe („Mission“) gelöst hat, z. B. Rechnen. Später (Phase 6) prüft die App nach 5 Minuten noch
einmal, ob er wach geblieben ist.

**Monetarisierung (später, Phase 8):** Freemium. Paywall erst nach drei erfolgreichen Weckvorgängen.
Abo und Lifetime-Kauf. Keine Werbung.

---

## 2. Bauplan: 10 Phasen

| Phase | Inhalt | Stand |
|---|---|---|
| 1 | Projekt und Designsystem | fertig |
| 2 | Alarm-Engine (AlarmKit, Fallback, Backup-Kette, Selbstheilung, Zeitzonen) | fertig, Build grün, **noch nicht auf echtem iPhone getestet** |
| 3 | Home und Alarm-Editor | großteils schon mit Phase 1–2 gebaut |
| 4 | Weckfluss: Vollbild-Alarm, Rechen-Mission, Notausstieg, Ergebnis speichern | **in Arbeit** (Logik + Tests fertig, Oberfläche halb, nicht committet) |
| 5 | Weitere Missionen: Schütteln, Memory, Foto, Bewegungs-Check | offen |
| 6 | Wach-Bestätigung nach 5 Minuten | offen |
| 7 | Onboarding mit Zwei-Minuten-Test | offen |
| 8 | Monetarisierung (StoreKit 2) | offen |
| 9 | Insights und Einstellungen | offen |
| 10 | Beta und Launch | offen |

---

## 3. Design

- Dunkel, ruhig, ein Akzent: Hintergrund `#0A0E1A`, Karten `#161D2E` / `#1C253A`,
  Akzent Lime `#C6FF4A` (Text darauf `#0A0E1A`), Text `#F5F7FA`, Sekundärtext `#96A0B4`,
  Fehler `#FF6B6B`, Erfolg `#7BE495`, Warnung `#FFC857`.
- Komponenten: PrimaryButton (Lime-Kapsel, 60 pt hoch), SecondaryButton (Outline), Karten mit 24 pt Radius,
  Chips, StatusPill, Fortschrittsbalken, ToggleRow, StatCard.
- Typografie: System-Schrift, Dynamic Type. Große Uhrzeiten mit `monospacedDigit`.
- Sprache: Deutsch (Englisch kommt später), kurze Sätze, du-Form.

---

## 4. Architektur

```
Packages/WachCore/        Reine Logik, nur Foundation, auf Linux testbar (swift test)
  Models.swift            Alarm, Mission, WakeResult, WakeLevel, PartnerMode, Difficulty, MissionType
  AlarmPlanner.swift      Berechnet konkrete Termine (Hauptalarm, Backups, Vorwarnung, Echos)
  AlarmReconciler.swift   Vergleicht Soll-Plan mit dem, was beim System geplant ist
  AlarmValidation.swift   Prüft Alarme vor dem Speichern (fehlende Mission, Vergangenheit, kurzer Schlaf)
  DeterministicUUID.swift Stabile UUIDs aus Strings (FNV-1a, UUIDv8) für AlarmKit-IDs
  PartnerRoute.swift      Fallback-Kette im Partner-Modus
  (neu, Phase 4) MathProblem.swift, WakeFlow.swift, WakeResultLog.swift

Wach/                     iOS-App
  App/                    WachApp, AppDelegate, AppState (zentraler Zustand), RootView (Tabs)
  Core/AlarmEngine/       AlarmScheduler, AlarmKitService, AlarmNotificationService,
                          AlarmAudioService, AlarmSound, AlarmReliabilityMonitor, WakeRouter, WatchStatus
  Core/Storage/           AlarmStore (JSON-Datei), SettingsStore (UserDefaults), (neu) ResultStore
  DesignSystem/           Farben, Typografie, Buttons, Karten, Formatierung
  Features/               Home, AlarmList, AlarmEditor, AlarmCheck, AlarmFlow (Weckscreen), Splash
project.yml               XcodeGen statt eingecheckter .xcodeproj
.github/workflows/ci.yml  Linux: Core-Tests. macOS (Xcode 26.3): Core-Tests + App-Build für Simulator
web/index.html            Browser-Prototyp zum Durchklicken (gleiche Planungslogik in JavaScript)
```

Speicherung: Alarme und Ergebnisse als JSON-Dateien in Application Support
(Dateischutz `completeUntilFirstUserAuthentication`, damit nachts nach dem ersten Entsperren lesbar),
kleine Einstellungen in UserDefaults. Die Spec wollte SwiftData; bewusst abgewichen (siehe 9.).

---

## 5. Datenmodell

```swift
struct Alarm {
    let id: UUID
    var time: Date              // Wiederholend: nur Stunde/Minute zählen. Einmalig: exakter Zeitpunkt.
    var weekdays: Set<Int>      // 1 = Sonntag … 7 = Samstag. Leer = einmalig.
    var isEnabled: Bool
    var label: String           // max. 40 Zeichen
    var soundName: String       // wach_aufbruch | wach_morgenlicht | wach_klar
    var wakeLevel: WakeLevel    // gentle (1 Mission, leicht) | normal (2, mittel) | hard (3, schwer)
    var missionIDs: [UUID]      // stabile IDs pro Missionstyp; Standard: Rechnen
    var partnerMode: PartnerMode // off | vibration | headphones | watch
    var backupEnabled: Bool     // Standard an
    var gentleWakeEnabled: Bool // Standard aus
    var createdAt: Date
}
struct Mission { id, type, title, subtitle, difficulty, priority (Start 50), isEnabled, lastUsedAt }
struct WakeResult { id, alarmID, date, missionType, attempts, duration, succeeded, verifiedAt }
```

Ältere gespeicherte Daten ohne neue Felder werden mit Standardwerten gelesen (eigener Decoder, getestet).

---

## 6. Die Alarm-Engine im Detail (Phase 2)

### 6.1 Zwei Wege zum Klingeln
1. **AlarmKit (iOS 26+, erlaubt):** Echte Systemalarme wie der Apple-Wecker. Klingeln im Stumm-Modus,
   im Fokus, bei geschlossener App, bis man reagiert. Vollbild auf dem Sperrbildschirm mit zwei Buttons:
   „Stopp“ und „Aufstehen“ (öffnet die App direkt im Weckscreen per App Intent).
2. **Fallback (iOS 17–25 oder AlarmKit verweigert):** Lokale Benachrichtigungen, `timeSensitive`
   (kommen durch den Fokus, wenn erlaubt). Eine Benachrichtigung klingelt höchstens 30 Sekunden,
   deshalb **Nachklingeln jede Minute** bis zum zweiten Backup. Die App warnt sichtbar:
   „Auf diesem Gerät ist der Alarm weniger zuverlässig. Bitte aktualisiere iOS.“
- Scheitert das Planen eines Systemalarms, wird sofort eine Benachrichtigung geplant (nie still scheitern).
- Vorwarnungen (2 Minuten vorher still, optional 30 Minuten vorher leise) sind immer Benachrichtigungen.

### 6.2 Konkrete Termine statt Wiederholungs-Trigger
Jeder Weckzeitpunkt wird einzeln geplant, rollierend für 14 Tage. Nur so kann man das Backup eines
einzelnen Morgens löschen, ohne die anderen Tage zu berühren.

Identifier: `wach.<AlarmUUID>.<Epoch-Sekunden der Weckzeit>.<Art><Index>`,
z. B. `wach.6F…A1.1796364600.backup2`. Die AlarmKit-ID ist eine deterministische UUID aus diesem String.

Pro Weckzeitpunkt (Beispiel 06:30, Backup an):

| Art | Zeit | Weg (AlarmKit-Fall) | Weg (Fallback) |
|---|---|---|---|
| preWake (nur wenn sanftes Aufwachen an) | 06:00 | Benachrichtigung, leise | Benachrichtigung |
| notice | 06:28 | stille Benachrichtigung | stille Benachrichtigung |
| main | 06:30 | Systemalarm | Benachrichtigung |
| echo 1–9 (ohne 5) | 06:31–06:39 | – | Benachrichtigung |
| backup1 | 06:35 | Systemalarm | Benachrichtigung |
| backup2 | 06:40 | Systemalarm, **immer hörbar** | Benachrichtigung, immer hörbar |

Limits: Fallback max. 60 ausstehende Benachrichtigungen (iOS-Limit 64). Reicht das nicht für 14 Tage,
werden nur ganze Weckzeitpunkte geplant und ein Wartungshinweis erinnert rechtzeitig, die App zu öffnen.
AlarmKit-Fall: max. 150 Termine.

Zeitberechnung: `Calendar.date(bySettingHour:minute:second:of:matchingPolicy: .nextTime,
repeatedTimePolicy: .first)` – bei Sommerzeit-Lücke (02:30 existiert nicht) wird auf die nächste gültige Zeit
geschoben, bei doppelter Stunde nur einmal geklingelt. Getestet.

### 6.3 Backup-Kette als „Mission-Wächter“
Den Systemalarm kann man auf dem Sperrbildschirm immer mit „Stopp“ beenden – ohne Mission. Das lässt
iOS nicht verhindern. Deshalb bleiben Backup 1 und 2 geplant, bis in der App die Mission geschafft ist.
Erst dann werden alle Termine dieses Morgens gelöscht (`markDone`), die übrigen Tage bleiben.

### 6.4 Abgleich und Selbstheilung
`reschedule` läuft bei App-Start, Rückkehr in den Vordergrund, jeder Änderung, Uhrzeit-/Zeitzonenwechsel
und Tageswechsel – streng nacheinander, nie parallel.
1. Soll-Plan berechnen.
2. Ist-Zustand vom System holen (ausstehende Benachrichtigungen, AlarmKit-Alarme).
3. Fehlendes planen, Veraltetes entfernen. Termine, die wir geplant hatten und die das System
   „verloren“ hat, werden neu geplant und dem Nutzer gemeldet („2 Alarm-Termine waren verschwunden …“).
4. Nach App-Update (Build-Nummer) oder Geräteneustart (Bootzeit aus `systemUptime`, 60 s Toleranz):
   alles beim System entfernen und frisch registrieren. Ein gerade klingelnder Alarm wird nie abgebrochen.
   Einschränkung: Das passiert erst beim nächsten Öffnen der App (iOS startet sie nicht selbst).

### 6.5 Zeitzonen
Wechselt die Zeitzone und es gibt aktive Alarme, fragt die App: „Ortszeit“ oder „Heimatzeit“.
Bis zur Antwort gilt die Heimatzeit (kein Alarm verschiebt sich unbemerkt). Zurück in der Heimatzone
gilt automatisch wieder Ortszeit.

### 6.6 Partner-Modus
- **Aus:** Ton über Lautsprecher.
- **Vibration:** stiller Ton (Systemalarm braucht eine Tondatei), nur Vibration.
- **Kopfhörer:** Ton; ohne Kopfhörer Fallback Vibration.
- **Watch:** stiller Ton auf dem iPhone; iOS spiegelt den Systemalarm auf die gekoppelte Watch
  (`WCSession.isPaired`). Fallback-Kette: Watch → Kopfhörer → Vibration → sehr leiser Ton.
- **Ausnahme:** Backup 2 (+10 Min.) klingelt immer hörbar. Begründung: Wer nach 10 Minuten noch schläft,
  soll lieber laut geweckt werden als gar nicht.

### 6.7 Ton in der App
Ist die App offen, spielt sie den Ton selbst (`AVAudioSession .playback`, Endlosschleife) mit
Lautstärke-Rampe je Weckstufe (sanft 15 % → 100 % in 30 s, normal 50 % → 100 % in 10 s, hart sofort 100 %),
plus Vibration alle 1,5 s. Systemalarme werden dann stumm geschaltet, Backups bleiben geplant.

### 6.8 Alarm-Check (vor dem Schlafen)
Prüft und erklärt mit Button „Beheben“: AlarmKit erlaubt, Benachrichtigungen (inkl. Ton), Lautstärke
(< 50 % = Warnung), Akku (< 20 % und nicht am Laden = Warnung), Fokus (AlarmKit: ok; Fallback:
zeitkritische Mitteilungen erlaubt?), Watch gekoppelt / Kopfhörer verbunden (nur wenn ein Alarm diesen
Modus nutzt), Planung vollständig. Zusammenfassung „Alles ist bereit“ oder „N Dinge brauchen Aufmerksamkeit“.
Dort gibt es auch „Test-Alarm in 1 Minute“.

---

## 7. Oberfläche (gebaut)

- **Splash** (max. 0,8 s).
- **Tabs:** Home, Alarme (Insights und Einstellungen folgen in Phase 9).
- **Home:** Gruß, Headline („Bereit für morgen?“), nächster Alarm als große Karte mit Restschlaf,
  Alarm-Check-Karte, Hinweise (reparierte Alarme, Fallback-Warnung), Button „Alarm hinzufügen“.
- **Alarme:** Liste (aktive zuerst, nach Uhrzeit), Schalter an/aus, Wischen links: duplizieren
  (Kopie startet ausgeschaltet), Wischen rechts: löschen. Leerer Zustand: „Noch kein Alarm. Füge deinen ersten hinzu.“
- **Alarm-Editor:** Uhrzeit-Rad, Wiederholung (Einmal, Werktage, Wochenende, Täglich, Eigene + Wochentage),
  Bezeichnung (40 Zeichen), Ton mit Vorschau, Weckstufe, Partner-Modus, Sanftes Aufwachen, Backup-Alarm.
  Warnung bei weniger als 4 Stunden Schlaf.
- **Weckscreen:** Vollbild, kann nicht weggewischt werden. Bisher „Ich bin wach“-Button;
  wird in Phase 4 durch die Mission ersetzt.

---

## 8. Phase 4 – was gerade entsteht

Spec: Vollbild-Alarm, Rechen-Mission, Notausstieg, Ergebnis speichern.
Gate: „Ein Alarm führt zuverlässig durch den Weckfluss und endet nur bei Erfolg oder Notausstieg.“

Umsetzung:
- **Rechnen:** Leicht = Addition bis 20, Mittel = Addition/Subtraktion bis 50, Schwer = Multiplikation bis 12.
  Keine Aufgaben mit 0 oder 1. Eigenes großes Zahlenfeld (60 pt Tasten).
- **Anzahl Missionen:** sanft 1, normal 2, hart 3. Startschwierigkeit folgt der Weckstufe.
- **Ablauf (`WakeFlow`, reine Logik, getestet):** Jede Mission max. 60 s; Zeit abgelaufen = Fehlversuch
  und neue Aufgabe, Ton wieder laut. Falsche Antwort: rotes Feld, Schütteln, Haptik, kurze Erklärung,
  gleiche Aufgabe erneut. Nach 3 Fehlversuchen: eine Stufe leichter, neue Aufgabe, Alarm ab dann dauerhaft laut.
  Während der Eingabe wird der Ton auf 35 % abgesenkt, nie stumm.
- **Notausstieg:** „Notausstieg: 5 Sekunden halten“, immer sichtbar. Mit VoiceOver: Aktion + Bestätigungsdialog.
  Beendet den Alarm, entfernt die Backups dieses Morgens, speichert ein Ergebnis mit `succeeded = false`.
- **Ergebnis:** `WakeResult` mit Weckzeit als `date`, Dauer vom Klingeln bis zum Ende, Versuchen.
  Pro Alarm und Weckzeit genau ein Ergebnis. 400 Tage aufbewahrt.
- **Abschluss:** „Geschafft. 06:34.“ und Vergleich „4 Minuten schneller als gestern“.
  „Morgenroutine starten“ kommt erst, wenn es die Morgenroutine gibt.

---

## 9. Bewusste Abweichungen von der Spec (DECISIONS.md)

1. AlarmKit statt nur Benachrichtigungen (v1-Spec), Mindest-iOS bleibt 17.
2. JSON-Dateien statt SwiftData (einfacher, vorhersagbar, nachts lesbar, gut testbar).
3. Backup 2 klingelt immer hörbar, auch im Partner-Modus.
4. Watch-Modus ohne eigene Watch-App (Spiegelung durch iOS); Watch-Akku nicht prüfbar.
5. Sanftes Aufwachen: Systemalarme haben feste Lautstärke, die 30-Minuten-Rampe gibt es nur als leise
   Vorwarnung plus langsamere Rampe in der App.
6. Insights- und Einstellungen-Tab erst in Phase 9 (keine leeren Platzhalter).
7. Nur 3 Töne statt 8, selbst erzeugt.
8. Kein Name im Gruß (kein Konto).
9. Notausstieg entfernt die Backups dieses Morgens.

---

## 10. Tests und Build

- 49 Unit-Tests (WachCore) grün auf Linux und macOS: Planung, Backup-Kette, Echos, Sommerzeit,
  Mitternacht, Systemlimit, Heimatzeitzone, Abgleich, Validierung, Partner-Fallback, Abwärtskompatibilität.
- Phase 4 bringt weitere Tests: Rechenaufgaben (Bereiche), WakeFlow (endet nur bei Erfolg/Notausstieg,
  Vereinfachung nach 3 Fehlern, Timer), Ergebnis-Protokoll (Speichern, Ersetzen, Vergleich mit gestern).
- CI: App baut mit Xcode 26.3 / iOS-26.2-SDK ohne Warnungen.
- **Nicht getestet:** auf einem echten iPhone (Stumm-Modus, gesperrt, App beendet, Neustart, Flugmodus,
  niedriger Akku, Watch-Spiegelung). Das ist die größte offene Lücke.

---

## 11. Bekannte Schwachstellen (bitte besonders prüfen)

1. „Stopp“ auf dem Sperrbildschirm umgeht die Mission; nur die Backups (+5, +10) halten dagegen.
   Nach Backup 2 kommt nichts mehr. Reicht das? Sollte es weitere Backups geben?
2. Ist die App im Hintergrund, spielt sie selbst keinen Ton (kein Background-Audio-Modus). Verlässt der
   Nutzer mitten in der Mission die App, verlässt sich alles auf die Backups.
3. Neuregistrierung nach Neustart passiert erst beim Öffnen der App.
4. Fallback-Modus: 9 Echos + 2 Backups pro Morgen verbrauchen viele der 64 Benachrichtigungs-Plätze;
   bei täglichen Alarmen reicht die Planung nur ca. 5 Tage, danach Wartungshinweis.
5. Partner-Modus „Vibration“ mit AlarmKit: stille Tondatei – vibriert das iPhone dabei zuverlässig?
6. Zeitzonen-Frage: Wird sie weggetippt, gilt die Heimatzeit, und sie kommt beim nächsten Öffnen wieder.
7. Ergebnisse nur lokal; geht das Handy verloren, sind sie weg (gewollt: keine Cloud).

---

## 12. Fragen an den Reviewer

1. Wo kann ein Alarm trotz allem **still scheitern**? Denk an: iOS-Updates, Speicher voll, App gelöscht
   und neu installiert, Datum manuell verstellt, Low-Power-Mode, Bildschirmzeit/Downtime, AirPods,
   CarPlay, Fokus-Filter, Sperrbildschirm-Widgets, Berechtigung nachträglich entzogen.
2. Ist die Backup-Kette (+5, +10) die richtige Balance zwischen „sicher wach“ und „nervig“?
3. Ist der Notausstieg (5 s halten) zu leicht oder zu schwer? Sollte er eine Grenze pro Woche haben?
4. Mission „Rechnen“: Sind die Schwierigkeitsstufen gut gewählt? Sind 60 s pro Mission richtig?
   Ist „Ton auf 35 % während der Eingabe“ sinnvoll?
5. Barrierefreiheit: Was fehlt für VoiceOver, Dynamic Type XXL, motorische Einschränkungen?
6. Datenschutz: Gibt es etwas, das App-Store-Review oder DSGVO stören könnte?
7. Was würde ein Schweraufsteher tun, um die App auszutricksen, und wie verhindern wir das?
8. Was fehlt dir im Produkt, damit es „perfekt“ ist? Bitte nach Wirkung sortieren.

Bitte antworte mit einer nummerierten Liste: Problem, warum es wichtig ist, konkreter Vorschlag,
Priorität (hoch/mittel/niedrig).

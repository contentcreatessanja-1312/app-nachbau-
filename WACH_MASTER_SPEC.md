# WACH! 2.0 — Master-Spec

Gilt ab Version 2.0 dieser Spec und ersetzt [`docs/WACH_MASTER_SPEC_v1.md`](docs/WACH_MASTER_SPEC_v1.md).
Abweichungen stehen in [`DECISIONS.md`](DECISIONS.md).

---

# ROLLE UND AUFTRAG

Du bist Lead iOS Engineer, Product Designer und QA in einer Person. Du baust die iOS-App „Wach!“ vollständig mit SwiftUI. Du triffst technische Entscheidungen selbstständig, aber du hältst dich an diese Spezifikation. Wenn ein Detail fehlt, wählst du die einfachste Lösung, die den Alarm zuverlässiger und die App verständlicher macht.

**Leitsatz:** Nicht der Alarm ist das Produkt. Das tatsächliche Aufstehen ist das Produkt.

**Positionierung:** Der einzige Wecker, der nur dich weckt – und fünf Minuten später prüft, ob du wirklich wach bist.

**Markenversprechen:**

- Ich werde wach.
- Mein Partner nicht.
- Ich werde nicht abgezockt.

**Nicht verhandelbar:**

- Ein Alarm muss klingeln.
- Ein Alarm darf niemals still scheitern.
- Keine Funktion darf die Alarm-Zuverlässigkeit verschlechtern.
- Keine Platzhalter in der finalen App.
- Keine erfundenen APIs. Prüfe jede Signatur gegen die installierte SDK-Dokumentation.
- Teste auf einem echten iPhone, nicht nur im Simulator.
- Arbeite in zehn Phasen. Gehe erst weiter, wenn das Gate der aktuellen Phase erfüllt ist.
- Dokumentiere jede Abweichung in `DECISIONS.md`.

---

# 1. PRODUKT

Wach! ist der ehrliche Wecker. Er weckt zuverlässig, lässt den Partner schlafen und beweist, dass der Nutzer wirklich aufgestanden ist.

**Zielgruppen:**

- Schweraufsteher, die den Wecker mehrfach drücken.
- Partner, die den anderen nicht mitwecken wollen.
- Schichtarbeiter mit wechselnden Weckzeiten.
- Menschen, die eine Morgenroutine aufbauen wollen.
- Menschen mit Hör-, Seh- oder Motorikeinschränkungen.

**Erfolgskennzahlen:**

- Alarm-Erfolgsrate über 99,9 Prozent in der Testmatrix.
- Crash-free Sessions über 99,5 Prozent.
- Verified Wake Rate über 80 Prozent.
- Conversion Free zu Plus: 4–6 Prozent.
- D30-Retention: 35–45 Prozent.
- App-Store-Bewertung über 4,5 Sterne.
- Erster Alarm in unter 45 Sekunden.

---

# 2. SCOPE

## P0 — Version 1.0

- AlarmKit-basierte Alarm-Engine.
- Fallback für ältere iOS-Versionen.
- Backup-Alarm und Selbstheilung.
- Alarm-Check vor dem Schlafen.
- Fünf Missionen: Rechnen, Schütteln, Memory, Foto, Bewegungs-Check.
- Wach-Bestätigung nach fünf Minuten.
- Partner-Modus: Watch, Kopfhörer, Vibration.
- Zwei-Minuten-Test im Onboarding.
- Home, Alarm-Liste, Alarm-Editor, Insights, Einstellungen.
- Paywall nach drei erfolgreichen Wecken.
- Abo und Lifetime-Kauf.
- Deutsch und Englisch.
- VoiceOver und Dynamic Type.

## P1 — Version 1.1

- Adaptive Mission Engine.
- Schichtarbeiter-Modus.
- Reise- und Zeitzonen-Modus.
- HomeKit-Lichtwecken.
- Widget und Live Activity.
- Apple-Watch-App.
- Wöchentlicher Morgenreport.
- Familienfreigabe.
- Feiertagskalender.

## P2 — Version 2.0

- Couple-Modus.
- Creator-Missionen.
- B2B-Schichtpläne.
- Android-App.
- Sprachsteuerung.
- Smart-Home-Szenen.

## Nicht bauen

- Kein KI-Chat.
- Keine Community.
- Keine Schlafphasen-Analyse mit medizinischen Aussagen.
- Keine Werbung im Weckmoment.
- Kein Konto.
- Keine Cloud-Pflicht.
- Keine Android-Version vor einem stabilen iOS-Release.

---

# 3. DESIGN

## Farben

- Hintergrund: `#0A0E1A`
- Karte: `#161D2E`
- Karte erhöht: `#1C253A`
- Primär: `#C6FF4A`
- Text: `#F5F7FA`
- Sekundärtext: `#96A0B4`
- Fehler: `#FF6B6B`
- Erfolg: `#7BE495`
- Trennlinie: `#2D3A56`

## Typografie

- Display: SF Pro Display Bold.
- Uhrzeit: 140–170 pt.
- Screen-Titel: 64–92 pt.
- Section-Titel: 36–40 pt.
- Body: 30–34 pt.
- Caption: 24–26 pt.
- Button: 30–36 pt Semibold.

## Abstände

- Horizontaler Rand: 24 pt.
- Kartenradius: 32–52 pt.
- Buttonhöhe: 80 pt.
- Section-Abstand: 40 pt.
- Listenabstand: 12 pt.

## Komponenten

- `PrimaryButton`: Lime, schwarze Schrift, 80 pt hoch, Radius 40.
- `SecondaryButton`: transparent, 2 pt Outline, weiße Schrift.
- `AlarmCard`: Uhrzeit, Status-Pill, Fortschrittsbalken, Chips.
- `StatCard`: Label, große Zahl, Fußnote.
- `MissionCard`: Nummer, Titel, Schwierigkeit, Dauer.
- `ToggleRow`: Titel, Untertitel, Lime-Toggle.
- `StatusPill`: grün, gelb oder rot mit Text.
- `BottomSheet`: für Auswahl und Bestätigung.

## Animationen

- Sanft, 0,25–0,4 Sekunden.
- Keine Bounce-Animationen im Weckfluss.
- Reduced Motion respektieren.
- Haptik bei jeder wichtigen Bestätigung.

## Grundstimmung

Dunkel, ruhig, erwachsen. Lime ist die einzige laute Farbe. Keine verspielten Illustrationen. Keine Fitness-App-Ästhetik. Keine Schuldgefühle in Texten.

---

# 4. NAVIGATION

```text
TabView
├── Home
├── Alarme
├── Insights
└── Einstellungen

Modal:
├── AlarmEditor
├── AlarmCheck
├── Paywall
├── MissionTest
└── WakeFlow (fullScreenCover)
```

Der Weckfluss ist ein `fullScreenCover` und kann nicht weggewischt werden. Der Notausstieg ist die einzige Möglichkeit, ihn zu verlassen.

---

# 5. SCREENS

## 5.1 Splash

- Maximal 0,8 Sekunden.
- Logo „WACH!“ in Lime.
- Kein Ladebalken, keine Werbung, kein Text.

## 5.2 Onboarding

**Screen 1 — Willkommen**

- Headline: „Wach werden. Nicht nur klingeln.“
- Subline: „Der Wecker, der dich wirklich aus dem Bett bekommt.“
- Primary: „Los geht’s“
- Footnote: „Kostenlos starten. Keine Werbung vor dem ersten Wecken.“

**Screen 2 — Ziel**

- Frage: „Was ist morgens dein größtes Problem?“
- Optionen: „Ich verschlafe oft.“, „Ich drücke den Wecker im Schlaf.“, „Ich wecke meinen Partner mit.“, „Ich komme nicht in den Tag.“
- Mehrfachauswahl.
- Primary: „Weiter“

**Screen 3 — Wecktyp**

- Frage: „Wie sollen wir dich wecken?“
- Sanft: „Leiser Start, eine einfache Mission.“
- Normal: „Klarer Alarm, zwei Missionen.“
- Hartnäckig: „Lauter Alarm, drei Missionen, kein einfaches Entkommen.“
- Empfehlung basierend auf Screen 2.
- Primary: „So wecken“

**Screen 4 — Erster Alarm**

- Time Picker, große Uhrzeit.
- Wochentage als Chips.
- Label: „Wecker 1“.
- Primary: „Alarm aktivieren“

**Screen 5 — Test**

- Headline: „Teste deinen Wecker jetzt.“
- Subline: „2 Minuten. Eine echte Mission. Kein Kauf nötig.“
- Primary: „Test starten“
- Secondary: „Später“

**Screen 6 — Berechtigungen**

- Erklärung: „Wach! braucht Benachrichtigungen, um dich zu wecken. Kein Konto. Keine Cloud.“
- Primary: „Benachrichtigungen erlauben“
- Secondary: „Später“

**Screen 7 — Fertig**

- „Dein erster Alarm steht.“
- Zeigt die Weckzeit.
- Primary: „Zum Wecker“
- Secondary: „Partner-Modus einrichten“

## 5.3 Home

**Header:**

- Tageszeitabhängige Begrüßung: „Guten Abend, Alex.“
- Subline: „Bereit für morgen?“

**AlarmCard:**

- Label: „NÄCHSTER ALARM“
- Uhrzeit: 160 pt.
- Status: „Morgen · Wecker 1“
- Fortschrittsbalken bis zum Alarm.
- „Noch 7 Std. 42 Min. Schlaf“
- Chips: „Sanft“, „Partner“
- Tap öffnet den Alarm-Editor.

**StatCards:**

- „LETZTE WOCHE“: 6 / 7 erfolgreich geweckt.
- „WACH-RATE“: 87 Prozent verified.
- „STREAK“: 12 Tage.

**Alarm-Check:**

- Drei Statuszeilen: Lautstärke, Akku, Fokus.
- Grün, gelb oder rot.
- Tap öffnet den Check.

**Morgenroutine:**

- Drei Aufgaben mit Checkbox.
- „Wasser trinken“, „Licht an“, „5 Minuten strecken“.
- Nutzer kann Aufgaben hinzufügen.

**Bottom Button:**

- „+ Alarm hinzufügen“

## 5.4 Alarm-Liste

- Liste aller Alarme.
- Jeder Eintrag: Uhrzeit, Label, Wochentage, Status.
- Swipe: löschen, duplizieren.
- Toggle zum Aktivieren.
- Leerer Zustand: „Noch kein Alarm. Füge deinen ersten hinzu.“
- Button: „+ Neuer Alarm“

## 5.5 Alarm-Editor

- Time Picker.
- Wiederholung: Einmal, Täglich, Werktags, Wochenende, Benutzerdefiniert.
- Label: Freitext, maximal 40 Zeichen.
- Ton: 8 Sounds mit 5-Sekunden-Preview.
- Weckstufe: Sanft, Normal, Hartnäckig.
- Missionen: Mehrfachauswahl.
- Partner-Modus: Aus, Vibration, Kopfhörer, Watch.
- Backup-Alarm: 5 Minuten später, Standard an.
- Sanftes Aufwachen: 30 Minuten Rampe, Standard aus.
- Speichern: „Alarm speichern“

**Validierung:**

- Mindestens eine Mission.
- Mindestens ein Ton.
- Bei „Einmal“ muss das Datum in der Zukunft liegen.
- Bei weniger als vier Stunden Schlaf: freundlicher Hinweis, keine Blockade.

## 5.6 Alarm-Check

- Prüft Benachrichtigungen, AlarmKit-Registrierung, Lautstärke, Akku, Fokusmodus, Watch-Verbindung.
- Jede Zeile: Icon, Titel, Status, Erklärung, Button „Beheben“.
- Abschluss: „Alles ist bereit“ oder „2 Dinge brauchen Aufmerksamkeit“.
- Primary: „Alles ist bereit“

## 5.7 Weckfluss

**Phase 1 — Vorwarnung**

- 30 Minuten vorher: optionaler sanfter Ton.
- 2 Minuten vorher: stille Notification „Dein Alarm startet in 2 Minuten.“

**Phase 2 — Alarm**

- Vollbild, dunkler Hintergrund.
- Uhrzeit oben, 48 pt.
- Headline: „Aufstehen!“
- Subline: „Löse die Aufgabe, um den Alarm zu beenden.“
- Mission 1 von 3.
- Große Antwortflächen.

**Phase 3 — Mission**

- Maximale Dauer: 60 Sekunden.
- Fehlversuch: kurze Erklärung, Haptic Error.
- Nach drei Fehlversuchen: Mission einfacher, Alarm lauter.
- Erfolg: nächste Mission oder Wach-Bestätigung.

**Phase 4 — Wach-Bestätigung**

- „Geschafft. 06:34.“
- „Bleib 5 Minuten wach. Wir prüfen es.“
- Countdown.
- Aufgabe: „Geh in die Küche und tippe auf ‚Ich bin wach‘.“
- Wenn keine Reaktion: Alarm erneut, leiser, aber hartnäckig.

**Phase 5 — Abschluss**

- „Du bist wach. 06:39.“
- „4 Minuten schneller als gestern.“
- Primary: „Morgenroutine starten“
- Secondary: „Zur Übersicht“

## 5.8 Insights

- Wecktreffer 7 und 30 Tage.
- Verified Wake Rate.
- Beste Mission.
- Durchschnittliche Zeit bis zum Aufstehen.
- Streak.
- Keine medizinischen Aussagen.
- Export als CSV optional.

## 5.9 Paywall

**Auslöser:** Nach drei erfolgreichen Wecken, frühestens nach 72 Stunden.

**Headline:** „Bleib wach. Ohne Kompromisse.“

**Subline:** „Alle Missionen, Partner-Modus und Wach-Bestätigung.“

**Features:**

- Alle 8 Missionen.
- Adaptives Lernen.
- Partner-Modus mit Watch.
- Backup-Alarm.
- Wach-Bestätigung.
- Morgenroutine.
- Langzeitstatistik.

**Preise:**

- Monatlich: 3,99 Euro.
- Jährlich: 24,99 Euro.
- Lifetime: 39,99 Euro.

**Regeln:**

- „7 Tage kostenlos testen“ nur beim Jahresabo.
- Lifetime immer sichtbar.
- Restore immer sichtbar.
- Kein Countdown.
- Keine künstliche Verknappung.
- Kein „Nein, ich will weiter verschlafen“-Button.

## 5.10 Einstellungen

- Alarme.
- Missionen.
- Töne.
- Partner-Modus.
- Backup-Alarm.
- Benachrichtigungen.
- Datenschutz.
- Über Wach!.
- Abo verwalten.
- App zurücksetzen.

---

# 6. ALARM-ENGINE

## 6.1 AlarmKit als primäre Engine

- Verwende AlarmKit für alle Alarme auf iOS 26 und neuer.
- AlarmKit-Alarme klingen durch Stummschaltung und Fokusmodus.
- Prüfe die aktuellen API-Signaturen gegen die installierte SDK-Dokumentation.
- Erfinde keine Klassennamen oder Methoden.
- Falls AlarmKit auf dem Gerät nicht verfügbar ist, nutze eine Fallback-Notification-Kette.

## 6.2 Fallback für ältere iOS-Versionen

- Lokale Notifications mit eigener Alarm-Kategorie.
- Audio über AVAudioSession.
- Backup-Alarm fünf Minuten später.
- Warnung im UI: „Auf diesem Gerät ist der Alarm weniger zuverlässig. Bitte aktualisiere iOS.“

## 6.3 Backup-Kette

- Primärer Alarm zur exakten Zeit.
- Backup 1: fünf Minuten später.
- Backup 2: zehn Minuten später, nur wenn der erste Alarm nicht bestätigt wurde.
- Jeder Backup-Alarm hat einen eigenen Identifier.
- Nach erfolgreicher Wach-Bestätigung werden alle Backups gelöscht.

## 6.4 Selbstheilung

- Beim App-Start: Alle Alarme laden und prüfen, ob sie im System registriert sind.
- Fehlende Alarme neu planen.
- Den Nutzer informieren, wenn ein Alarm neu geplant wurde.
- Nach einem Neustart des Geräts: Alle Alarme erneut registrieren.
- Nach einem App-Update: Alle Alarme erneut registrieren.

## 6.5 Zeitzonen und Zeitumstellung

- Alarme werden in der lokalen Zeitzone gespeichert.
- Bei Zeitzonenwechsel: Der Nutzer wird gefragt, ob der Alarm zur lokalen Zeit oder zur Heimatzeit klingen soll.
- Bei Zeitumstellung: Kein doppelter Alarm, kein fehlender Alarm.
- Tests für Frühjahr und Herbst.

## 6.6 Audio

- AVAudioSession mit `.playback`.
- Ton startet leise und wird über 30 Minuten lauter, wenn sanftes Aufwachen aktiv ist.
- Bei Partner-Modus: keine Audioausgabe.
- Bei Kopfhörern: Audio über den aktuellen Ausgang.
- Der Ton muss auch bei stummgeschaltetem Gerät abspielen.
- Nach dem Ende: AudioSession sauber deaktivieren.

## 6.7 Benachrichtigungen

- Kategorie `ALARM` mit eigener UI.
- Keine stillen Benachrichtigungen für Alarme.
- Jede Benachrichtigung hat einen eindeutigen Identifier.
- Keine Benachrichtigung ohne vorherige Berechtigung.
- Deep Link in den Weckfluss.

---

# 7. MISSIONEN

Jede Mission hat:

- Titel.
- Untertitel.
- Schwierigkeit.
- Maximale Dauer.
- Erfolgskriterium.
- Fehlerszenario.
- Barrierefreie Alternative.
- Haptic-Feedback.
- Keine Netzwerkabhängigkeit.

## Rechnen

- Leicht: Addition bis 20.
- Mittel: Addition und Subtraktion bis 50.
- Schwer: Multiplikation bis 12.
- Eigenes Keypad.
- Falsche Eingabe: rotes Feld, Haptic Error.
- Nach drei Fehlern: einfachere Aufgabe.

## Schütteln

- 30-mal schütteln.
- Fortschrittsring.
- Haptic alle 10 Bewegungen.
- Alternative: 10-mal auf großen Button tippen.

## Memory

- 6 Karten, 3 Paare.
- 90 Sekunden.
- Karten drehen mit Animation.
- Alternative: 4 Karten, 2 Paare.

## Foto

- Aufgabe: „Fotografiere etwas Grünes“, „Fotografiere deine Zahnbürste“, „Fotografiere ein Licht“.
- Lokale Farb- und Helligkeitsanalyse.
- Kein Upload.
- Bei Unsicherheit: Bestätigung durch den Nutzer.
- Kamera verweigert: Fallback auf Rechnen.

## Bewegungs-Check

- 20 Schritte.
- Pedometer, falls verfügbar.
- Fallback: 30 Sekunden auf der Stelle treten.
- Keine Bewegungsdaten verlassen das Gerät.

## Zahnbürsten-Scan

- Foto der Zahnbürste.
- Lokale Objekterkennung.
- Fallback: Foto mit Zahnbürste im Bild.

## Licht an

- Kamera misst Helligkeit.
- Ziel: heller als 300 Lux.
- Fallback: 10 Sekunden Licht an und Button halten.

## Code eingeben

- Vierstelliger Code im Bad oder in der Küche.
- Nutzer legt den Code beim Einrichten fest.
- Falscher Code: Haptic Error, neuer Versuch.

---

# 8. ADAPTIVE MISSION ENGINE

**Ziel:** Missionen sollen abwechslungsreich bleiben und zuverlässig wach machen.

**Signale:**

- Erfolgsquote pro Mission.
- Durchschnittliche Versuche.
- Durchschnittliche Dauer.
- Tageszeit.
- Weckstufe.
- Nutzerfeedback: „Zu leicht“, „Genau richtig“, „Zu schwer“.

**Startwert:** Jede Mission beginnt mit Priorität 50.

**Regeln:**

- Erfolg beim ersten Versuch: Priorität minus 5.
- Mehr als zwei Versuche: Priorität plus 10.
- „Zu leicht“: Priorität plus 15.
- „Zu schwer“: Priorität minus 15.
- Priorität unter 20: Mission wird seltener gezeigt.
- Priorität über 80: Mission wird häufiger gezeigt.
- Mindestens drei Missionen bleiben immer aktiv.
- Der Nutzer kann Missionen manuell sperren.
- Die Engine darf keine Mission erzwingen, die der Nutzer deaktiviert hat.

**Auswahlalgorithmus:**

1. Alle aktivierten Missionen nehmen.
2. Nach Priorität sortieren.
3. Die letzten drei verwendeten Missionen nach hinten sortieren.
4. Gewichtete Zufallsauswahl.
5. Bei Gleichstand die Mission mit der längeren Nichtverwendung wählen.

---

# 9. WACH-BESTÄTIGUNG

1. Letzte Mission erfolgreich.
2. Timer startet: 5 Minuten.
3. Der Nutzer sieht einen Countdown.
4. Nach 5 Minuten: Aufgabe „Geh in die Küche und tippe auf ‚Ich bin wach‘.“
5. Wenn der Nutzer tippt: Wach bestätigt.
6. Wenn nicht: Alarm erneut, leiser, aber hartnäckig.
7. Nach zwei fehlgeschlagenen Bestätigungen: Alarm mit voller Lautstärke.

**Regeln:**

- Die Bestätigung darf nicht übersprungen werden.
- Der Notausstieg bleibt verfügbar.
- Die Bestätigung wird nur lokal gespeichert.
- Keine Kamera- oder Mikrofonpflicht.
- Barrierefreie Alternative: 30 Sekunden aktive Bewegung oder ein großer Button.

---

# 10. PARTNER-MODUS

**Optionen:** Aus, Vibration, Kopfhörer, Apple Watch.

**Verhalten:**

- Watch: Haptik-Alarm am Handgelenk, iPhone bleibt stumm.
- Kopfhörer: Audio über den aktuellen Bluetooth-Ausgang.
- Vibration: Nur Haptik, kein Ton.
- Fallback: Watch, dann Kopfhörer, dann Vibration, dann sehr leiser Ton.

**Status vor dem Schlafen:**

- „Watch verbunden, Akku 62 Prozent, Partner-Modus bereit.“
- „Keine Kopfhörer verbunden. Fallback: Vibration.“
- „Watch nicht verbunden. Bitte laden oder Kopfhörer anschließen.“

---

# 11. DATENMODELLE

```swift
struct Alarm: Identifiable, Codable {
    let id: UUID
    var time: Date
    var weekdays: Set<Int>
    var isEnabled: Bool
    var label: String
    var soundName: String
    var wakeLevel: WakeLevel
    var missionIDs: [UUID]
    var partnerMode: PartnerMode
    var backupEnabled: Bool
    var gentleWakeEnabled: Bool
    var createdAt: Date
}

struct Mission: Identifiable, Codable {
    let id: UUID
    var type: MissionType
    var title: String
    var subtitle: String
    var difficulty: Difficulty
    var priority: Int
    var isEnabled: Bool
    var lastUsedAt: Date?
}

struct WakeResult: Identifiable, Codable {
    let id: UUID
    let alarmID: UUID
    let date: Date
    let missionType: MissionType
    let attempts: Int
    let duration: TimeInterval
    let succeeded: Bool
    let verifiedAt: Date?
}

enum WakeLevel: String, Codable { case gentle, normal, hard }
enum PartnerMode: String, Codable { case off, vibration, headphones, watch }
enum Difficulty: String, Codable { case easy, medium, hard }
```

---

# 12. STATE MACHINE

```text
idle
  -> preWake
  -> ringing
  -> mission
  -> missionFailed
  -> missionSuccess
  -> nextMission
  -> verificationPending
  -> verificationSuccess
  -> completed

verificationPending
  -> verificationFailed
  -> ringing
```

**Regeln:**

- `idle`: Kein Alarm aktiv.
- `preWake`: 30 Minuten vor dem Alarm.
- `ringing`: Exakte Weckzeit.
- `mission`: Aktive Mission.
- `missionFailed`: Lautstärke erhöhen, Mission vereinfachen.
- `verificationPending`: Fünf-Minuten-Timer.
- `verificationFailed`: Alarm erneut auslösen.
- `completed`: Ergebnis speichern, Audio stoppen.

---

# 13. PERSISTENZ

- SwiftData für Alarme, Missionen und Ergebnisse.
- UserDefaults für einfache Einstellungen.
- Keychain für Purchase-Identifier.
- Kein Backend in Version 1.0.
- Keine Cloud-Synchronisation.
- Keine Analytics ohne Opt-in.

---

# 14. MONETARISIERUNG

**Produkte:**

- `wach.plus.monthly` — 3,99 Euro.
- `wach.plus.yearly` — 24,99 Euro.
- `wach.lifetime` — 39,99 Euro.
- Entitlement: `plus`.

**Regeln:**

- Kostenlos: ein Alarm, drei Missionen, Grundstatistik.
- Premium: alle Missionen, Partner-Modus, Wach-Bestätigung, Backup, Morgenroutine.
- Keine Werbung vor dem ersten Wecken.
- Keine Werbung im Weckmoment.
- Rewarded Ads nur optional im Statistikbereich.
- Familienfreigabe für Premium.
- 14 Tage Rückerstattung ohne Diskussion.

**Kaufabwicklung:**

- StoreKit 2 für Produkte.
- RevenueCat für Entitlements und Restore.
- Kaufstatus beim Start und bei Rückkehr aus dem Hintergrund prüfen.
- Fehlerfälle: Zahlung abgebrochen, Netzwerkfehler, Restore fehlgeschlagen.
- Jeder Fehler bekommt eine verständliche deutsche Meldung.

---

# 15. ANALYTICS

**Events:**

- `onboarding_started`
- `onboarding_completed`
- `alarm_created`
- `alarm_enabled`
- `alarm_fired`
- `mission_started`
- `mission_completed`
- `mission_failed`
- `alarm_completed`
- `alarm_missed`
- `verification_started`
- `verification_success`
- `verification_failed`
- `paywall_shown`
- `purchase_started`
- `purchase_completed`
- `purchase_failed`
- `settings_changed`

**Eigenschaften:** `wake_level`, `mission_type`, `attempts`, `duration`, `partner_mode`, `is_premium`, `app_version`, `ios_version`.

**Datenschutz:** Keine Werbe-ID, keine Standortdaten, keine Kontaktdaten, kein Upload von Fotos, Analytics opt-in.

---

# 16. BARRIEREFREIHEIT

- VoiceOver für alle Screens.
- Dynamic Type bis XXL.
- Kontrast mindestens 4,5:1.
- Keine Information nur über Farbe.
- Haptik für alle wichtigen Aktionen.
- Reduced Motion respektieren.
- Jede Mission hat eine barrierefreie Alternative.
- Notausstieg immer erreichbar.
- Testmodus für Missionen.
- Keine zeitkritischen Aufgaben ohne Alternative.

---

# 17. LOKALISIERUNG

- Deutsch und Englisch in Version 1.0.
- Alle Texte in `Localizable.strings`.
- Keine hartcodierten Strings.
- Datums- und Zeitformate folgen dem System.
- Deutsche Texte dürfen länger sein.
- Buttons müssen bei großer Schrift passen.

---

# 18. TESTING

## Unit Tests

- AlarmScheduler plant korrekte Zeiten.
- Backup-Alarm wird korrekt berechnet.
- Zeitumstellung erzeugt keinen doppelten Alarm.
- MissionEngine wählt nach Priorität.
- WakeResult wird korrekt gespeichert.
- PurchaseManager erkennt Entitlements.
- Verification-Timer läuft korrekt.

## UI Tests

- Onboarding bis zum ersten Alarm.
- Alarm erstellen, bearbeiten, löschen.
- Mission erfolgreich abschließen.
- Mission scheitern und Notausstieg nutzen.
- Wach-Bestätigung erfolgreich.
- Wach-Bestätigung scheitern und erneuter Alarm.
- Paywall kaufen und restore.

## Manuelle Testmatrix

- iPhone mit iOS 26 und AlarmKit.
- iPhone mit älterem iOS und Fallback.
- Gerät im Flugmodus.
- Gerät mit stummgeschaltetem Ton.
- Gerät mit niedrigem Akku.
- Gerät nach Neustart.
- Gerät mit verbundener Apple Watch.
- Gerät mit Bluetooth-Kopfhörern.
- Gerät mit Fokusmodus.
- Gerät mit Zeitumstellung.
- Gerät mit VoiceOver.
- Gerät mit Dynamic Type XXL.

---

# 19. ZEHN PHASEN

## Phase 1 — Projekt und Designsystem

- Xcode-Projekt anlegen.
- Ordnerstruktur.
- Farben, Typografie, Komponenten.
- Dark Mode prüfen.
- Build muss laufen.

**Gate:** App startet, zeigt einen leeren Home-Screen im finalen Design.

## Phase 2 — Alarm-Engine

- Alarm-Modell.
- AlarmKit-Integration.
- Fallback-Notifications.
- Backup-Alarm.
- Selbstheilung.
- Tests.

**Gate:** Ein Alarm klingelt auf einem echten Gerät, auch im Flugmodus und bei stummgeschaltetem Ton.

## Phase 3 — Home und Alarm-Editor

- Home.
- Alarm-Liste.
- Alarm-Editor.
- Alarm-Check.

**Gate:** Nutzer kann einen Alarm anlegen, bearbeiten und löschen. Der Check zeigt den korrekten Status.

## Phase 4 — Weckfluss

- Vollbild-Alarm.
- Rechenmission.
- Notausstieg.
- Ergebnis speichern.

**Gate:** Ein Alarm führt zuverlässig durch den Weckfluss und endet nur bei Erfolg oder Notausstieg.

## Phase 5 — Missionen

- Schütteln.
- Memory.
- Foto.
- Bewegungs-Check.
- Barrierefreie Alternativen.

**Gate:** Alle fünf Missionen sind spielbar und haben einen Fallback.

## Phase 6 — Wach-Bestätigung

- Fünf-Minuten-Timer.
- Bestätigungsaufgabe.
- Erneuter Alarm bei Fehlschlag.
- Tests.

**Gate:** Ein simulierter Fehlschlag löst den Alarm erneut aus.

## Phase 7 — Onboarding

- Sieben Screens.
- Zwei-Minuten-Test.
- Berechtigungen.
- Erster Alarm.

**Gate:** Ein neuer Nutzer ist in unter 45 Sekunden beim ersten Alarm.

## Phase 8 — Monetarisierung

- StoreKit.
- RevenueCat.
- Paywall.
- Lifetime.
- Restore.

**Gate:** Kauf und Restore funktionieren im Sandbox-Modus.

## Phase 9 — Insights und Einstellungen

- Statistik.
- Missionen verwalten.
- Datenschutz.
- Abo verwalten.

**Gate:** Alle Einstellungen wirken sofort und werden gespeichert.

## Phase 10 — Beta und Launch

- TestFlight.
- 50 Tester.
- Crash-Analyse.
- App-Store-Metadaten.
- Screenshots.
- Launch.

**Gate:** 7 Nächte ohne verpassten Alarm und ohne Crash.

---

# 20. APP-STORE-METADATEN

**Name:** Wach! — Der ehrliche Wecker

**Untertitel:** Wach werden, ohne den Partner zu wecken.

**Keywords:** Wecker mit Missionen, Schweraufsteher, sanfter Wecker, Alarmy Alternative, Partner Modus, Wecker ohne Werbung, Wecker Apple Watch

**Beschreibung:**

„Wach! ist der Wecker, der dich wirklich aus dem Bett bekommt. Mit adaptiven Missionen, sanftem Aufwachen und einem Partner-Modus, der deinen Partner schlafen lässt. Wach! prüft fünf Minuten nach dem Alarm, ob du wirklich wach bist. Kein Konto. Keine Cloud. Keine Werbung vor dem ersten Wecken.“

**Screenshots:**

1. „Wach werden. Nicht nur klingeln.“
2. „Dein Partner bleibt liegen.“
3. „5 Minuten später: Bist du wirklich wach?“
4. „Missionen, die nicht langweilig werden.“
5. „Kein Konto. Keine Cloud.“
6. „Dein Alarm-Check.“

---

# 21. LAUNCH-PLAN

**Woche 1:** TestFlight mit 50 Nutzern, 20 Konkurrenz-Rezensionen analysieren, drei TikTok-Videos produzieren.

**Woche 2:** App Store Einreichung, Product Hunt vorbereiten, Landing Page mit Warteliste.

**Woche 3:** Launch, täglich Bewertungen beantworten, Conversion und Crashes auswerten.

**Woche 4:** Erstes Update mit den drei häufigsten Wünschen, A/B-Test der Paywall, zweite Content-Welle.

---

# 22. ARBEITSANWEISUNG

- Lies die gesamte Spezifikation, bevor du Code schreibst.
- Arbeite Phase für Phase.
- Baue keine Funktion, die nicht in dieser Spezifikation steht, ohne zu fragen.
- Bevorzuge einfache, robuste Lösungen.
- Schreibe Tests für die Alarm-Engine, bevor du UI baust.
- Nutze keine externen APIs für Missionen.
- Lade keine Nutzerdaten hoch.
- Verwende keine Platzhaltertexte.
- Prüfe nach jedem Schritt, ob der Build läuft.
- Teste Alarme auf einem echten Gerät.
- Wenn du zwischen „mehr Features“ und „zuverlässiger Alarm“ wählst, wähle den zuverlässigen Alarm.
- Dokumentiere jede Abweichung in `DECISIONS.md`.
- Frage nicht nach Bestätigung für Details, die hier klar geregelt sind.
- Frage nur, wenn eine Entscheidung die Alarm-Zuverlässigkeit oder die Privatsphäre betrifft.

---

# 23. DEFINITION OF DONE

Die App ist fertig, wenn:

- Ein Alarm auf einem echten iPhone zuverlässig klingelt.
- AlarmKit verwendet wird, wo verfügbar.
- Der Fallback auf älteren iOS-Versionen funktioniert.
- Der Backup-Alarm funktioniert.
- Die Selbstheilung nach Neustart funktioniert.
- Alle fünf Missionen spielbar sind.
- Jede Mission eine barrierefreie Alternative hat.
- Die Wach-Bestätigung funktioniert.
- Der Partner-Modus über Watch, Kopfhörer und Vibration funktioniert.
- Onboarding und Zwei-Minuten-Test funktionieren.
- Paywall, Kauf und Restore funktionieren.
- Die App auf Deutsch und Englisch läuft.
- VoiceOver und Dynamic Type getestet sind.
- Keine Crashs in sieben Nächten Testbetrieb.
- Die App-Store-Metadaten vollständig sind.

---

# 24. ERSTER AUFTRAG

Beginne mit Phase 1 und Phase 2. Liefere danach einen lauffähigen Build, der einen Alarm mit AlarmKit zuverlässig plant und auf einem echten Gerät auslöst. Erst wenn das funktioniert, baust du den Rest.

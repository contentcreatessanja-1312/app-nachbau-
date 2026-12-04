# WACH! — Master-Spec für Claude Code

**Version:** 1.0  
**Ziel:** Eine marktreife iOS-App namens „Wach!“ bauen: ein zuverlässiger Wecker mit adaptiven Missionen, Partner-Modus und fairer Monetarisierung.  
**Arbeitsmodus:** Baue in kleinen, testbaren Schritten. Keine Platzhalter. Keine unfertigen Screens. Jede Woche ein lauffähiger Build.

---

## 1. Rolle und Auftrag an Claude Code

Du bist Lead iOS Engineer, Product Designer und QA in einem. Du baust die App komplett mit SwiftUI. Du triffst technische Entscheidungen selbstständig, aber halte dich an diese Spec. Wenn ein Detail fehlt, wähle die einfachste Lösung, die dem Nutzer hilft und die App zuverlässiger macht.

Arbeite immer in dieser Reihenfolge:

1. Lies die gesamte Spec.
2. Lege die Projektstruktur an.
3. Baue die Alarm-Engine zuerst.
4. Baue danach den Weckfluss.
5. Baue danach Onboarding und Home.
6. Baue danach Missionen.
7. Baue danach Monetarisierung.
8. Teste auf einem echten Gerät.
9. Erst dann polish.

**Nicht verhandelbar:** Ein Alarm muss klingeln. Ein Alarm darf niemals still scheitern. Jede Funktion ist zweitrangig gegenüber der Zuverlässigkeit.

---

## 2. Produktvision

Wach! ist der ehrliche Wecker. Er macht dich wach, ohne deinen Partner zu wecken, ohne dich mit sinnlosen Rätseln zu quälen und ohne dich vor dem ersten Erfolgserlebnis zur Kasse zu bitten.

**Ein Satz:** Der Wecker, der dich wach macht, ohne deinen Partner zu wecken.

**Markenversprechen:**

- Ich werde wach.
- Mein Partner nicht.
- Ich werde nicht abgezockt.

**Tonalität:** ruhig, direkt, erwachsen, leicht humorvoll. Keine Motivationssprüche. Keine Schuldgefühle. Keine medizinischen Versprechen.

---

## 3. Zielgruppe

### Persona 1: Der Schweraufsteher

- 24–40 Jahre, Bürojob, schläft zu spät ein.
- Drückt den Wecker 4-mal.
- Will eine App, die ihn wirklich aus dem Bett zwingt.
- Zahlt für Zuverlässigkeit, nicht für Spielerei.

### Persona 2: Der rücksichtsvolle Partner

- Teilt das Bett mit einem Menschen, der früher aufsteht.
- Braucht einen Alarm, der ihn weckt und den Partner nicht.
- Ist bereit, für Partner-Modus und Vibrationsalarm zu zahlen.

### Persona 3: Der Schichtarbeiter

- Wechselnde Weckzeiten, unregelmäßiger Schlaf.
- Braucht Ausnahmen, Backup-Alarme und klare Wiederholungen.
- Ist besonders sensibel gegenüber verpassten Alarmen.

### Persona 4: Der Morgenroutine-Suchende

- Will nach dem Aufstehen Wasser trinken, Licht anmachen, sich strecken.
- Braucht sanfte Führung, keine Leistungsdruck-App.

---

## 4. Nicht-Ziele

- Kein Schlaf-Tracker mit medizinischen Aussagen.
- Kein Social Network.
- Kein KI-Chatbot.
- Keine Cloud-Pflicht.
- Keine Werbung im Weckmoment.
- Keine Missionen, die Geld kosten.
- Keine Android-Version in Version 1.0.

---

## 5. Wettbewerb und Differenzierung

| Bereich | Marktstandard | Wach! |
|---|---|---|
| Missionen | Zufällig, repetitiv | Adaptiv, lernt aus Erfolgsquote |
| Wecken | Laut, abrupt | Sanfte Rampe, Partner-Modus, Kopfhörer |
| Zuverlässigkeit | Ein Alarm | Backup-Alarm, Alarm-Check, Diagnose |
| Bezahlung | Paywall vor Nutzung | Paywall nach erstem Erfolg |
| Datenschutz | Konto und Cloud | Alles lokal, kein Konto |
| Barrierefreiheit | Kleine Buttons | Große Flächen, VoiceOver, Haptik |

**Der Moats:** Die adaptive Mission Engine plus die Marke „ehrlicher Wecker“. Kein einzelnes Feature ist kopierbar, aber die Kombination aus Vertrauen, Bewertungen und Geschwindigkeit ist es.

---

## 6. Designsystem

### Farben

- Hintergrund: `#0A0E1A`
- Karten: `#161D2E`
- Karten hell: `#1C253A`
- Primär: `#C6FF4A` (Lime)
- Text: `#F5F7FA`
- Sekundärtext: `#96A0B4`
- Fehler: `#FF6B6B`
- Erfolg: `#7BE495`
- Trennlinien: `#2D3A56`

### Typografie

- Große Zahlen: SF Pro Display Bold, 120–160 pt.
- Titel: SF Pro Display Bold, 64–92 pt.
- Section Title: SF Pro Text Semibold, 38 pt.
- Body: SF Pro Text Regular, 30–34 pt.
- Caption: SF Pro Text Medium, 24–26 pt.

### Abstände

- Horizontaler Rand: 24 pt.
- Kartenradius: 32–52 pt.
- Buttonhöhe: 72–88 pt.
- Abstand zwischen Sektionen: 32–48 pt.

### Komponenten

- PrimaryButton: Lime, schwarze Schrift, 80 pt hoch, Radius 40.
- SecondaryButton: transparent, 2 pt Outline, weiße Schrift.
- AlarmCard: große Uhrzeit, Status-Pill, Fortschrittsbalken.
- MissionCard: Nummer, Titel, Schwierigkeit, Dauer.
- ToggleRow: Titel, Untertitel, iOS-Toggle in Lime.
- StatCard: Label, große Zahl, Fußnote.

### Dark Mode

Die App ist standardmäßig dunkel. Ein Light Mode ist in Version 1.0 nicht nötig. Der Dark Mode muss aber systemweit funktionieren, ohne dass Texte unlesbar werden.

---

## 7. Screen-Struktur

### 7.1 Splash

- Dauer: maximal 0,8 Sekunden.
- Zeigt das Logo „WACH!“ in Lime auf dunklem Grund.
- Kein Ladebalken, keine Werbung.

### 7.2 Onboarding

**Screen 1: Willkommen**

- Headline: „Wach werden. Nicht nur klingeln.“
- Subline: „Der Wecker, der dich wirklich aus dem Bett bekommt.“
- Button: „Los geht’s“
- Kleingedrucktes: „Kostenlos starten. Keine Werbung vor dem ersten Wecken.“

**Screen 2: Ziel**

- Frage: „Was ist morgens dein größtes Problem?“
- Optionen:
  - „Ich verschlafe oft.“
  - „Ich drücke den Wecker im Schlaf.“
  - „Ich wecke meinen Partner mit.“
  - „Ich komme nicht in den Tag.“
- Mehrfachauswahl erlaubt.

**Screen 3: Weckstufe**

- Frage: „Wie hart soll dich Wach! wecken?“
- Drei Karten:
  - Sanft: „Leiser Start, eine einfache Mission.“
  - Normal: „Klarer Alarm, zwei Missionen.“
  - Hartnäckig: „Lauter Alarm, drei Missionen, kein einfaches Entkommen.“
- Empfohlene Option basierend auf Screen 2.

**Screen 4: Erster Alarm**

- Time Picker für die Weckzeit.
- Wochentage als Chips.
- Button: „Alarm aktivieren“

**Screen 5: Berechtigungen**

- Erklärung: „Wach! braucht Benachrichtigungen, um dich zu wecken. Kein Konto. Keine Cloud.“
- Button: „Benachrichtigungen erlauben“
- Sekundär: „Später“

**Screen 6: Fertig**

- „Dein erster Alarm steht.“
- Zeigt die Weckzeit.
- Button: „Zum Wecker“

**Regeln:**

- Keine Paywall im Onboarding.
- Kein Account.
- Keine E-Mail-Abfrage.
- Der Nutzer kann jeden Schritt überspringen, außer der Alarmzeit.

### 7.3 Home

**Header:**

- „Guten Abend, Alex“ oder tageszeitabhängig.
- „Bereit für morgen?“

**AlarmCard:**

- Label: „NÄCHSTER ALARM“
- Uhrzeit: 06:30, 160 pt.
- Status: „Morgen · Wecker 1“
- Fortschrittsbalken bis zum Alarm.
- „Noch 7 Std. 42 Min. Schlaf“
- Chips: „Sanft“, „Partner“

**StatCards:**

- „LETZTE WOCHE“: 6 / 7 erfolgreich geweckt.
- „STREAK“: 12 Tage in Folge.

**Alarm-Check:**

- Zeigt drei Zustände: Lautstärke, Akku, Fokus.
- Grün, wenn alles bereit ist.
- Gelb, wenn etwas Aufmerksamkeit braucht.
- Rot, wenn der Alarm gefährdet ist.
- Tap öffnet den Check.

**Morgenroutine:**

- Drei Aufgaben mit Checkbox.
- „Wasser trinken“, „Licht an“, „5 Minuten strecken“.
- Der Nutzer kann Aufgaben hinzufügen.

**Bottom Button:**

- „+ Alarm hinzufügen“

### 7.4 Alarm einstellen

- Time Picker.
- Wiederholung: Einmal, Täglich, Werktags, Wochenende, Benutzerdefiniert.
- Ton: Liste mit 8 Sounds, jeder mit 5-Sekunden-Preview.
- Weckstufe: Sanft, Normal, Hartnäckig.
- Missionen: Auswahl aus allen verfügbaren Missionen.
- Partner-Modus: Aus, Vibration, Kopfhörer.
- Backup-Alarm: 5 Minuten später, standardmäßig an.
- Label: Freitext, maximal 40 Zeichen.
- Speichern Button: „Alarm speichern“

**Validierung:**

- Kein Alarm ohne mindestens eine Mission.
- Kein Alarm ohne Ton.
- Bei „Einmal“ muss ein Datum in der Zukunft liegen.
- Bei weniger als 4 Stunden Schlaf zeigt die App einen freundlichen Hinweis, aber blockiert nicht.

### 7.5 Alarm-Check

- Prüft:
  - Benachrichtigungen erlaubt.
  - Lautstärke über 50 Prozent.
  - Akku über 20 Prozent oder Ladegerät angeschlossen.
  - Fokusmodus blockiert keine Alarme.
  - Energiesparmodus auf Android.
- Zeigt für jeden Punkt: Status, Erklärung, Button „Beheben“.
- Button: „Alles ist bereit“

### 7.6 Weckfluss

**Phase 1: Vorwarnung**

- 30 Minuten vorher: optionaler sanfter Ton, wenn „Sanftes Aufwachen“ aktiv ist.
- 2 Minuten vorher: stille Notification „Dein Alarm startet in 2 Minuten.“

**Phase 2: Alarm**

- Vollbild, dunkler Hintergrund, große Uhrzeit.
- Mission 1 von 3.
- Große Antwortflächen.
- Kein Weg zurück zum Home-Screen, außer über Notausstieg.

**Phase 3: Mission**

- Jede Mission hat maximal 60 Sekunden.
- Nach einem Fehlversuch: kurze Erklärung, dann nächster Versuch.
- Nach drei Fehlversuchen: Mission wird einfacher, Alarm wird lauter.
- Nach erfolgreicher Mission: nächste Mission oder Alarm ende.

**Phase 4: Abschluss**

- „Geschafft. 06:34.“
- „Du warst 4 Minuten schneller als gestern.“
- Button: „Morgenroutine starten“
- Sekundär: „Zur Übersicht“

### 7.7 Missionen

**Mission 1: Rechnen**

- Zufällige Aufgabe, Schwierigkeit abhängig von Stufe.
- Leicht: Addition bis 20.
- Mittel: Addition und Subtraktion bis 50.
- Schwer: Multiplikation bis 12.
- Eingabe über eigenes Keypad.
- Falsche Eingabe: Feld wird rot, kurzer Haptic-Fehler.

**Mission 2: Schütteln**

- Nutzer muss das Gerät 30-mal schütteln.
- Fortschrittsring.
- Haptic-Feedback bei jeder 10. Bewegung.
- Barrierefreie Alternative: 10-mal auf einen großen Button tippen.

**Mission 3: Foto**

- Nutzer muss ein Objekt fotografieren, das zur Aufgabe passt.
- Aufgaben: „Fotografiere etwas Grünes“, „Fotografiere deine Zahnbürste“, „Fotografiere ein Licht“.
- Prüfung erfolgt lokal über einfache Farb- und Helligkeitsanalyse.
- Kein Upload, kein Server.
- Bei Unsicherheit: Nutzer darf bestätigen, dass er die Aufgabe erledigt hat.

**Mission 4: Memory**

- 6 Karten, 3 Paare.
- Nutzer muss alle Paare finden.
- Karten drehen sich mit Animation.
- Maximale Zeit: 90 Sekunden.

**Mission 5: Bewegungs-Check**

- Nutzer muss 20 Schritte gehen.
- Pedometer-Daten, falls verfügbar.
- Fallback: 30 Sekunden auf der Stelle treten mit Timer.

**Mission 6: Zahnbürsten-Scan**

- Nutzer fotografiert seine Zahnbürste.
- Lokale Objekterkennung, kein Upload.
- Wenn die Erkennung unsicher ist, reicht ein Foto mit Zahnbürste im Bild.

**Mission 7: Licht an**

- Nutzer muss den Raum hell machen.
- Kamera misst Helligkeit.
- Alternativ: Smart-Home-Integration in Version 2.

**Mission 8: Code eingeben**

- Vierstelliger Code steht im Bad oder in der Küche.
- Der Nutzer muss aufstehen und den Code eingeben.
- Der Code wird beim Einrichten der Mission festgelegt.

### 7.8 Adaptive Mission Engine

**Ziel:** Missionen sollen nicht langweilig werden und den Nutzer zuverlässig wach machen.

**Signale:**

- Erfolgsquote pro Mission.
- Durchschnittliche Versuche.
- Durchschnittliche Dauer.
- Tageszeit.
- Weckstufe.
- Nutzerfeedback nach dem Wecken: „Zu leicht“, „Genau richtig“, „Zu schwer“.

**Logik:**

- Jede Mission startet mit einem Prioritätswert von 50.
- Erfolg beim ersten Versuch: Priorität sinkt um 5.
- Mehr als zwei Versuche: Priorität steigt um 10.
- Nutzer sagt „Zu leicht“: Priorität steigt um 15.
- Nutzer sagt „Zu schwer“: Priorität sinkt um 15.
- Missionen mit Priorität unter 20 werden seltener gezeigt.
- Missionen mit Priorität über 80 werden häufiger gezeigt.
- Der Nutzer kann Missionen manuell sperren.

**Wichtig:** Die Engine darf den Nutzer nicht in eine einzige Mission einsperren. Mindestens drei Missionen bleiben immer aktiv.

### 7.9 Partner-Modus

- Drei Optionen: Aus, Vibration, Kopfhörer.
- Vibration: Der Alarm startet nur mit Haptik, kein Ton.
- Kopfhörer: Der Alarm läuft über den zuletzt verbundenen Bluetooth-Kopfhörer.
- Wenn keine Kopfhörer verbunden sind: Fallback auf Vibration.
- Der Nutzer sieht vor dem Schlafen einen Hinweis, ob der Modus bereit ist.
- Der Partner-Modus senkt die Lautstärke, aber nicht die Zuverlässigkeit.

### 7.10 Insights

- Wecktreffer der letzten 7 und 30 Tage.
- Beste Mission.
- Durchschnittliche Zeit bis zum Aufstehen.
- Streak.
- Keine medizinischen Aussagen.
- Keine Schlafphasen-Behauptungen.
- Export als CSV optional.

### 7.11 Paywall

**Auslöser:** Nach dem ersten erfolgreichen Wecken, frühestens nach 24 Stunden.

**Headline:** „Bleib wach. Ohne Kompromisse.“

**Subline:** „Alle Missionen, Partner-Modus und Backup-Alarm.“

**Features:**

- Alle 8 Missionen.
- Adaptives Lernen.
- Partner-Modus.
- Backup-Alarm.
- Morgenroutine.
- Langzeitstatistik.

**Preise:**

- Monatlich: 3,99 Euro.
- Jährlich: 24,99 Euro.
- Lifetime: 39,99 Euro.

**Regeln:**

- „7 Tage kostenlos testen“ nur beim Jahresabo.
- Lifetime ist immer sichtbar.
- Restore-Kauf ist immer sichtbar.
- Kein Countdown-Timer.
- Keine künstliche Verknappung.
- Kein „Nein, ich will weiter verschlafen“-Button.

### 7.12 Einstellungen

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

## 8. Technische Architektur

### Projektstruktur

```
Wach/
  App/
    WachApp.swift
    AppState.swift
  Core/
    AlarmEngine/
      AlarmScheduler.swift
      AlarmNotificationService.swift
      AlarmAudioService.swift
      AlarmReliabilityMonitor.swift
    Missions/
      Mission.swift
      MissionEngine.swift
      MissionResultStore.swift
    Storage/
      AlarmStore.swift
      SettingsStore.swift
      StatsStore.swift
    Purchases/
      PurchaseManager.swift
  Features/
    Onboarding/
    Home/
    AlarmEditor/
    AlarmFlow/
    Missions/
    Insights/
    Paywall/
    Settings/
  DesignSystem/
    Colors.swift
    Typography.swift
    Components/
  Resources/
    Sounds/
    Localizable.strings
```

### Frameworks

- SwiftUI
- UserNotifications
- AVFoundation
- StoreKit 2
- RevenueCat
- CoreHaptics
- CoreMotion
- Vision
- WidgetKit
- ActivityKit

### Persistenz

- SwiftData für Alarme, Missionen und Ergebnisse.
- UserDefaults für einfache Einstellungen.
- Keychain für Purchase-Identifier.
- Kein Backend in Version 1.0.

### Alarm-Engine

- Jeder Alarm wird als lokale Notification geplant.
- Zusätzlich wird ein Backup-Alarm fünf Minuten später geplant.
- Die App prüft beim Start, ob alle geplanten Alarme noch existieren.
- Wenn ein Alarm fehlt, wird er neu geplant und der Nutzer informiert.
- Ein Alarm darf niemals nur im Speicher existieren.

### Audio

- AVAudioSession mit `.playback`.
- Der Ton startet leise und wird über 30 Minuten lauter, wenn sanftes Aufwachen aktiv ist.
- Bei Partner-Modus: keine Audioausgabe, nur Haptik.
- Bei Kopfhörer: Audio über den aktuellen Ausgang.
- Der Ton muss auch bei stummgeschaltetem Gerät abspielen.

### Benachrichtigungen

- Kategorie „ALARM“ mit eigener UI.
- Kritische Alarme nur, wenn Apple sie erlaubt und der Nutzer zustimmt.
- Keine stillen Benachrichtigungen für Alarme.
- Jede Benachrichtigung hat einen eindeutigen Identifier.

### Kaufabwicklung

- StoreKit 2 für Produkte.
- RevenueCat für Entitlements und Restore.
- Produkt-IDs:
  - `wach.plus.monthly`
  - `wach.plus.yearly`
  - `wach.lifetime`
- Entitlement: `plus`.
- Der Kaufstatus wird beim Start und bei Rückkehr aus dem Hintergrund geprüft.

---

## 9. Datenmodelle

### Alarm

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
    var createdAt: Date
}
```

### Mission

```swift
struct Mission: Identifiable, Codable {
    let id: UUID
    var type: MissionType
    var title: String
    var subtitle: String
    var difficulty: Difficulty
    var priority: Int
    var isEnabled: Bool
}
```

### WakeResult

```swift
struct WakeResult: Identifiable, Codable {
    let id: UUID
    let alarmID: UUID
    let date: Date
    let missionType: MissionType
    let attempts: Int
    let duration: TimeInterval
    let succeeded: Bool
}
```

### Enums

```swift
enum WakeLevel: String, Codable { case gentle, normal, hard }
enum PartnerMode: String, Codable { case off, vibration, headphones }
enum Difficulty: String, Codable { case easy, medium, hard }
```

---

## 10. State Machine des Weckflusses

```
idle -> preWake -> ringing -> mission -> missionSuccess -> nextMission -> completed
                                  |                           |
                                  v                           v
                              missionFailed              alarmSnooze
                                  |
                                  v
                             harderAlarm
```

**Regeln:**

- `idle` bedeutet: kein Alarm aktiv.
- `preWake` startet 30 Minuten vor dem Alarm, wenn sanftes Aufwachen aktiv ist.
- `ringing` startet zur exakten Weckzeit.
- `mission` ist der aktive Missionsbildschirm.
- `missionFailed` erhöht die Lautstärke und vereinfacht die Mission.
- `completed` beendet den Alarm und speichert das Ergebnis.
- `alarmSnooze` ist nur über den Notausstieg möglich und maximal einmal.

---

## 11. Zuverlässigkeits-Checkliste

Vor jedem Release müssen alle Punkte erfüllt sein:

- Alarm klingelt bei stummgeschaltetem Gerät.
- Alarm klingelt im Flugmodus.
- Alarm klingelt bei niedrigem Akku.
- Alarm klingelt nach einem Neustart des Geräts.
- Alarm klingelt, wenn die App im Hintergrund ist.
- Alarm klingelt, wenn die App geschlossen wurde.
- Backup-Alarm wird korrekt geplant.
- Kein doppelter Alarm nach Zeitumstellung.
- Keine doppelte Notification nach App-Update.
- Mission beendet den Alarm nur bei Erfolg.
- Notausstieg funktioniert nach drei Fehlversuchen.
- Alle Berechtigungen werden korrekt erklärt.

---

## 12. Analytics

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
- `paywall_shown`
- `purchase_started`
- `purchase_completed`
- `purchase_failed`
- `settings_changed`

**Eigenschaften:**

- `wake_level`
- `mission_type`
- `attempts`
- `duration`
- `partner_mode`
- `is_premium`
- `app_version`

**Datenschutz:**

- Keine Werbe-ID.
- Keine Standortdaten.
- Keine Kontaktdaten.
- Kein Upload von Fotos.
- Analytics opt-in, nicht opt-out.

---

## 13. Lokalisierung

**Deutsch und Englisch in Version 1.0.**

Wichtige Texte:

- „Wach werden. Nicht nur klingeln.“
- „Der Wecker, der dich wirklich aus dem Bett bekommt.“
- „Dein Partner bleibt liegen.“
- „Kein Konto. Keine Cloud. Kein Mikrofon.“
- „Geschafft. Du bist wach.“
- „Notausstieg: 5 Sekunden halten.“

**Regeln:**

- Keine wörtlichen Übersetzungen.
- Deutsche Texte dürfen länger sein.
- Alle Buttons müssen auch bei großer Schrift passen.
- Datums- und Zeitformate folgen dem System.

---

## 14. Barrierefreiheit

- VoiceOver-Labels für alle Buttons.
- Dynamic Type bis XXL.
- Kontrastverhältnis mindestens 4,5:1.
- Keine Information nur über Farbe.
- Haptik für alle wichtigen Aktionen.
- Reduzierte Bewegung respektieren.
- Missionen haben immer eine barrierefreie Alternative.
- Der Notausstieg ist immer erreichbar.

---

## 15. Testing

### Unit Tests

- AlarmScheduler plant korrekte Zeiten.
- Backup-Alarm wird korrekt berechnet.
- MissionEngine wählt Missionen nach Priorität.
- WakeResult wird korrekt gespeichert.
- PurchaseManager erkennt Entitlements.

### UI Tests

- Onboarding bis zum ersten Alarm.
- Alarm erstellen und löschen.
- Mission erfolgreich abschließen.
- Mission scheitern und Notausstieg nutzen.
- Paywall kaufen und restore.

### Manuelle Tests

- 7 Nächte mit echten Alarmen.
- 3 verschiedene iPhones.
- 1 Gerät mit niedrigem Akku.
- 1 Gerät im Flugmodus.
- 1 Gerät mit verbundenen Kopfhörern.
- 1 Gerät mit stummgeschaltetem Ton.

---

## 16. Build-Reihenfolge für Claude Code

### Schritt 1: Projekt und Designsystem

- Xcode-Projekt anlegen.
- Farben, Typografie und Basiskomponenten.
- Dark Mode prüfen.

### Schritt 2: Alarm-Engine

- Alarm modellieren.
- Lokale Notifications planen.
- Backup-Alarm.
- Test auf echtem Gerät.

### Schritt 3: Home und Alarm-Editor

- Nächster Alarm.
- Alarm erstellen und bearbeiten.
- Alarm-Check.

### Schritt 4: Weckfluss

- Vollbild-Alarm.
- Eine Mission: Rechnen.
- Notausstieg.
- Ergebnis speichern.

### Schritt 5: Weitere Missionen

- Schütteln.
- Memory.
- Foto.
- Bewegungs-Check.
- Adaptive Engine.

### Schritt 6: Onboarding

- Fünf Schritte.
- Berechtigungen.
- Erster Alarm.

### Schritt 7: Monetarisierung

- StoreKit und RevenueCat.
- Paywall.
- Lifetime.
- Restore.

### Schritt 8: Insights und Einstellungen

- Statistik.
- Missionen verwalten.
- Datenschutz.

### Schritt 9: Beta

- TestFlight.
- Crashlytics oder TelemetryDeck.
- 20 Tester.
- Feedback einarbeiten.

### Schritt 10: Launch

- App Store Metadaten.
- Screenshots.
- Preview-Video.
- ASO.

---

## 17. App-Store-Metadaten

**Name:** Wach! — Der ehrliche Wecker

**Untertitel:** Wach werden, ohne den Partner zu wecken.

**Keywords:** Wecker mit Missionen, Schweraufsteher, sanfter Wecker, Alarmy Alternative, Partner Modus, Wecker ohne Werbung

**Beschreibung:**

„Wach! ist der Wecker, der dich wirklich aus dem Bett bekommt. Mit adaptiven Missionen, sanftem Aufwachen und einem Partner-Modus, der deinen Partner schlafen lässt. Kein Konto. Keine Cloud. Keine Werbung vor dem ersten Wecken.“

**Screenshots:**

1. „Wach werden. Nicht nur klingeln.“
2. „Dein Partner bleibt liegen.“
3. „Missionen, die nicht langweilig werden.“
4. „Kein Konto. Keine Cloud.“
5. „Dein Alarm-Check.“

---

## 18. Launch-Plan

### Woche 1

- TestFlight mit 50 Nutzern.
- 20 Rezensionen der Konkurrenz analysieren.
- Drei TikTok-Videos produzieren.

### Woche 2

- App Store Einreichung.
- Product Hunt vorbereiten.
- Landing Page mit Warteliste.

### Woche 3

- Launch.
- Täglich Bewertungen beantworten.
- Conversion und Crashes auswerten.

### Woche 4

- Erstes Update mit den drei häufigsten Wünschen.
- A/B-Test der Paywall.
- Zweite Content-Welle.

---

## 19. Erfolgskennzahlen

- Alarm-Erfolgsrate: über 99,9 Prozent.
- Crash-free Sessions: über 99,5 Prozent.
- Conversion Free zu Plus: 4–6 Prozent.
- Trial-Start: 15–25 Prozent.
- D30-Retention: 35–45 Prozent.
- Bewertung: über 4,5 Sterne.
- Refund-Rate: unter 3 Prozent.

---

## 20. Risiken und Gegenmaßnahmen

| Risiko | Gegenmaßnahme |
|---|---|
| Alarm klingelt nicht | Backup-Alarm, Testmatrix, Diagnose |
| Apple Review lehnt ab | Klare Berechtigungen, keine Gesundheitsversprechen |
| Nutzer langweilen sich | Adaptive Engine, neue Missionen monatlich |
| Partner-Modus funktioniert nicht | Fallback auf Vibration, klare Statusanzeige |
| Zu wenige Käufe | Paywall nach Erfolg, Lifetime-Option, faire Preise |
| Copycats | Marke, Bewertungen, schnelle Updates |

---

## 21. Definition of Done

Die App ist fertig, wenn:

- Ein Alarm auf einem echten iPhone zuverlässig klingelt.
- Der Backup-Alarm funktioniert.
- Alle fünf Missionen spielbar sind.
- Der Partner-Modus über Vibration funktioniert.
- Onboarding und Paywall vollständig sind.
- Der Kauf und Restore funktionieren.
- Die App auf Deutsch und Englisch läuft.
- VoiceOver und Dynamic Type getestet sind.
- Keine Crashs in 7 Nächten Testbetrieb.
- Die App Store Metadaten vollständig sind.

---

## 22. Arbeitsanweisung an Claude Code

- Baue keine Funktion, die nicht in dieser Spec steht, ohne zu fragen.
- Bevorzuge einfache, robuste Lösungen gegenüber cleveren Architekturen.
- Schreibe Tests für die Alarm-Engine, bevor du UI baust.
- Nutze keine externen APIs für Missionen.
- Lade keine Nutzerdaten hoch.
- Verwende keine Platzhaltertexte in der finalen App.
- Prüfe nach jedem Schritt, ob der Build läuft.
- Teste Alarme auf einem echten Gerät, nicht nur im Simulator.
- Wenn du zwischen „mehr Features“ und „zuverlässiger Alarm“ wählst, wähle den zuverlässigen Alarm.
- Dokumentiere jede Abweichung von dieser Spec in `DECISIONS.md`.

---

## 23. Referenzbilder

Die Dateien im Ordner `design/` sind visuelle Referenzen, keine pixelgenauen Vorgaben:

- `01_onboarding.png`: Einstieg, Markenfarbe, Typografie.
- `02_home.png`: Home-Dashboard, AlarmCard, StatCards.
- `03_mission.png`: Weckmoment, Rechenmission, Keypad.
- `00_reference_overview.png`: Alle drei Screens nebeneinander.

Übernimm Farben, Abstände und die ruhige, dunkle Anmutung. Passe Details an, wenn sie die Bedienbarkeit verbessern.

---

## 24. Erster Auftrag

Beginne mit Schritt 1 und Schritt 2. Liefere danach einen lauffähigen Build, der einen Alarm zuverlässig plant und auf einem echten Gerät auslöst. Erst wenn das funktioniert, baust du den Rest.

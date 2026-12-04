# DECISIONS

Abweichungen und Präzisierungen gegenüber `WACH_MASTER_SPEC.md`. Neueste oben.

## Wach! 2.0, Phase 1 + 2

Die Spec 2.0 ersetzt die erste Spec (alte Fassung: `docs/WACH_MASTER_SPEC_v1.md`). Die Entscheidungen
weiter unten gelten weiter, soweit hier nichts anderes steht.

### Backup-Kette: +5 und +10 Minuten
Jeder Weckzeitpunkt plant Hauptalarm, Backup 1 (+5) und Backup 2 (+10) mit eigenen Identifiern
(`…backup1`, `…backup2`, AlarmKit-IDs deterministisch daraus abgeleitet). Alle werden erst nach der
Wach-Bestätigung entfernt. Im Benachrichtigungs-Fallback klingelt dazwischen jede Minute ein Echo.
**Backup 2 klingelt immer hörbar**, auch im Partner-Modus „Vibration“ oder „Watch“: Wer nach 10 Minuten
noch nicht reagiert hat, wird lieber laut geweckt als gar nicht („Ein Alarm muss klingeln“).

### Partner-Modus Watch
Kein Watch-Target in Phase 1–2. Der Systemalarm (AlarmKit) wird von iOS auf eine gekoppelte Apple Watch
gespiegelt, wenn das iPhone gesperrt ist; Wach! spielt dafür einen stillen Ton auf dem iPhone.
Ob die Watch gekoppelt ist, liefert `WCSession.isPaired`; ob sie getragen wird oder geladen ist, kann eine
iPhone-App ohne Watch-App nicht wissen. Fallback-Kette: Watch → Kopfhörer → Vibration → sehr leiser Ton
(`PartnerRoute`, getestet). Im Vordergrund vibriert das iPhone zusätzlich, weil iOS dann nichts spiegelt.
Akku der Watch im Alarm-Check erst mit eigener Watch-App (später).

### Sanftes Aufwachen
`gentleWakeEnabled` (Standard aus) plant 30 Minuten vorher eine leise Benachrichtigung (im Partner-Modus
still) und macht die Rampe im Weckscreen langsamer. Eine echte 30-Minuten-Lautstärkerampe ist mit
Systemalarmen nicht möglich: AlarmKit spielt den Ton in fester Lautstärke.

### Selbstheilung nach Neustart und Update
Beim ersten Abgleich nach einem App-Update (Build-Nummer) oder Geräteneustart (Bootzeit aus
`systemUptime`, Toleranz 60 s) werden alle Termine komplett neu registriert, nicht nur abgeglichen.
Ein gerade klingelnder Systemalarm wird dabei nie abgebrochen. Hinweis: iOS startet die App nach einem
Neustart nicht von selbst; AlarmKit-Alarme und Benachrichtigungen überleben den Neustart aber im System.
Die Neuregistrierung passiert beim nächsten Öffnen.

### Zeitzone: Ortszeit oder Heimatzeit
Ändert sich die Zeitzone und es gibt aktive Alarme, fragt die App „Ortszeit“ oder „Heimatzeit“. Bis zur
Antwort gilt die Heimatzeit, damit sich kein Alarm unbemerkt verschiebt. Zurück in der Heimatzeitzone
gilt automatisch wieder Ortszeit. Zeitumstellung (Sommerzeit) ist in den Planer-Tests abgedeckt.

### Ältere iOS-Versionen
Ohne AlarmKit (iOS 17–25) zeigt Home und Alarm-Check: „Auf diesem Gerät ist der Alarm weniger
zuverlässig. Bitte aktualisiere iOS.“

### Navigation
TabView mit Home und Alarme. Insights und Einstellungen kommen mit Phase 9, damit keine leeren
Platzhalter-Tabs entstehen. Die Alarmliste ist aus Home in den Tab „Alarme“ gewandert
(Wischen: löschen / duplizieren; Duplikate starten ausgeschaltet).

### Speicherung
Weiterhin JSON-Datei statt SwiftData (siehe unten). Neue Felder (`gentleWakeEnabled`,
`Mission.lastUsedAt`, `WakeResult.verifiedAt`) werden aus älteren Dateien mit Standardwerten gelesen.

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
- StatCards und Morgenroutine im Home (brauchen Daten aus Schritt 4).
- Onboarding (Schritt 6). Bis dahin fragt die App beim ersten gespeicherten Alarm nach den Berechtigungen.
- Englische Lokalisierung. Texte sind vorerst deutsch im Code.
- Name im Gruß („Guten Abend, Alex“): Die App fragt keinen Namen ab (kein Konto), daher nur „Guten Abend“.
- Töne: 3 statt 8 (Aufbruch, Morgenlicht, Klar), selbst erzeugt, je 28 s. Weitere folgen.

## Phasen 3–10: Weckfluss, Missionen, Bestätigung, Monetarisierung, Insights, Einstellungen

- **Missionen-Auswahl** (`MissionEngine`): gewichtete Zufallsauswahl ohne Wiederholung innerhalb eines Morgens, Priorität 0…100 lernt aus Versuchen (−5 beim ersten Versuch, +10 bei mehr als 2) und aus dem Feedback „zu leicht/zu schwer“ (±15). Mindestens 3 Missionen bleiben aktiv.
- **Barrierefreie Alternativen**: Rechnen → Multiple Choice, Schütteln → 10 Taps, Memory → 2 Paare, Licht → 10 s halten, Foto/Zahnbürste/Code → Rechnen. Ohne Kamera-Erlaubnis fällt Foto automatisch auf Rechnen zurück. Kein Alarm darf an einer fehlenden Berechtigung hängen bleiben.
- **Fotoprüfung**: auf dem Gerät. Grün per Pixelanteil, Licht per Helligkeit (plus EXIF-BrightnessValue als Lux-Schätzung), Zahnbürste per Vision-Labels; ist Vision unsicher, fragt die App nach („Ist deine Zahnbürste auf dem Foto?“) statt den Nutzer festzuhalten. Fotos werden nie gespeichert.
- **Wach-Bestätigung**: 5 Minuten Wartezeit, dann 60 s Fenster. Ein Sicherheitsalarm (`FireKind.verify`) wird als echter Termin geplant, damit die Prüfung auch klingelt, wenn die App beendet wird. Zweiter Fehlschlag: volle Lautstärke.
- **Notausstieg**: 5 Sekunden halten (VoiceOver: Aktion mit Bestätigung). Beendet Alarm, Backups und Bestätigung dieses Morgens und zählt als nicht geschafft.
- **Verpasste Weckvorgänge** werden beim nächsten Öffnen als nicht geschafft eingetragen, damit Statistik und Streak ehrlich bleiben. Test-Alarme zählen nie.
- **Kennenlernphase statt sofortiger Paywall**: alles frei, bis 3 erfolgreiche Weckvorgänge UND 72 Stunden seit Installation erreicht sind. Danach einmalig die Paywall. Kostenlos bleiben 1 aktiver Alarm, Rechnen/Schütteln/Memory und die **Backup-Alarme** (Abweichung: Zuverlässigkeit ist kein Premium-Merkmal). Bestehende aktive Alarme werden nie automatisch abgeschaltet.
- **StoreKit 2 statt RevenueCat**: kein externer Dienst und kein API-Schlüssel nötig; Produkte `wach.plus.monthly`, `wach.plus.yearly` (Testzeitraum nur hier), `wach.lifetime`. `Wach.storekit` für lokale Tests im Schema hinterlegt. Der Premium-Status wird zwischengespeichert, damit morgens ohne Netz nichts verloren geht.
- **Analytics**: Opt-in, standardmäßig aus, zählt nur lokal. Es gibt in 1.0 keinen Server – die Datenschutzangaben bleiben dadurch einfach („Daten nicht erfasst“).
- **Lokalisierung**: `tr(deutsch, englisch)` statt Localizable.strings. Beide Sprachen stehen direkt nebeneinander im Code und können nicht auseinanderlaufen. Usage-Texte über `en.lproj/InfoPlist.strings`. Einige ältere Bildschirme (Alarm-Check, Alarmliste) sind noch nur deutsch.
- **Nutzungsbedingungen**: Apples Standard-EULA. Datenschutzerklärung in der App (Einstellungen → Datenschutz), keine erfundene Web-Adresse.
- **Nicht in diesem Repository machbar** (Phase 10): App-Store-Connect-Einträge, TestFlight, Testpersonen, Screenshots auf Geräten, echte Preise. Die Produkt-IDs und Texte sind vorbereitet.
- **Browser-Prototyp** (`web/index.html`): bildet alle Phasen nach, inklusive echter Planungs-, Missions- und Freischaltlogik. Käufe sind dort nur simuliert; ein Browser-Tab kann nicht wecken, wenn er geschlossen ist.

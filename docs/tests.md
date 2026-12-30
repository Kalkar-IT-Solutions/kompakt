# Tests

## Automatisch

```bash
flutter analyze
flutter test                               # Unit-, Widget- und Golden-Tests
node --test supabase/tests/parse_test.ts   # Parser der Edge Function
```

Die Goldens (`test/golden/`) zeigen jede Seite auf Telefon (375 × 812), iPad
(1024 × 1366) und Web (1440 × 900), hell und dunkel, mit normaler und
doppelter Schrift, dazu die englische App auf dem Telefon. Läuft Text über,
schlägt der Test fehl. Nach einer gewollten Änderung:

```bash
flutter test test/golden --update-goldens
```

## Von Hand, 26. Oktober 2026

Build aus `feature/polish`, echte Daten aus der Edge Function.

| Plattform | Größe | Geprüft | Ergebnis |
|---|---|---|---|
| iOS-Simulator, iPhone 6,9″ | 440 × 956, hochkant | Start mit vier Kacheln, Sprachwahl, Abfall: Bezirk wählen, Erinnerung einschalten (Systemdialog „Mitteilungen“ erscheint, Schalter steht danach an), Termine bis zum Ende scrollen | in Ordnung |
| iOS-Simulator, iPhone 6,9″ | 956 × 440, quer | Abfall | Fund: Bei der zweispaltigen Ansicht scrollte die linke Spalte weg und ließ eine leere Fläche. Behoben: Zweispaltig nur ab 840 × 600, dann bleibt die Auswahl stehen und nur die Termine scrollen. Quer auf dem Telefon jetzt einspaltig. |
| Web (Chrome-Engine) | 375 × 812 | Start, Wetter, Abfall, Termine, Info | in Ordnung, Partnerfläche „Ihr Betrieb hier?“ erscheint |
| Web | 768 × 1024 | Start (2 × 2 Kacheln), Abfall | in Ordnung |
| Web | 1024 × 768, dunkel | Start, Sprachwechsel auf Englisch, Termine, Stern setzen, „Mein Kalender“ | in Ordnung, gemerkter Termin erscheint im Kalender |
| Web | 1280 × 800 / 1440 × 900 | Start (4 Kacheln in einer Reihe), Abfall zweispaltig | in Ordnung nach dem Fix oben |

Nicht geprüft:

- **Android:** Auf dem Mac ist kein Emulator eingerichtet. Die Goldens decken
  das Layout ab, Benachrichtigungen auf Android sind ungeprüft.
- **iPad-Simulator:** braucht eine Freigabe im Simulator-Panel, die beim Test
  nicht erteilt war. Ersatz: iPhone quer (956 breit) und Web 1024 × 768; die
  iPad-Goldens laufen mit 1024 × 1366.
- **Straße tippen im Simulator:** Einfügen per Simulator war unzuverlässig
  (iOS fragt nach Einfügeerlaubnis). Die Suche ist in `waste_test.dart`
  abgedeckt.
- **VoiceOver/TalkBack** am echten Gerät.

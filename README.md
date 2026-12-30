# Kalkar Kompakt

Öffentliche Infos zu Kalkar auf einen Blick: Warnungen, Wetter und Rhein,
Abfuhrtermine, Termine und Ratssitzungen, Einkaufen, Essen & Trinken,
Vereine, Rathaus, Bus und Karte, für die 13 Ortsteile, auf Deutsch und
Englisch, hell und dunkel, im Designsystem Horizont.

Eine Flutter-Codebasis für iPhone, iPad, Android-Handy, Android-Tablet und
das Web. Kein Konto, kein Tracking, keine Werbenetzwerke, Daten nur aus
öffentlichen Quellen.

- Web-App: https://kalkar-it.de/kompakt/app/, Landingpage: https://kalkar-it.de/kompakt/
- Kennung in beiden Stores: `de.kalkarit.kompakt`
- Kein Angebot der Stadt Kalkar, sondern ein Projekt von Kalkar IT Solutions
- Kostenlos, ohne Werbung, Quelltext unter der MIT-Lizenz

## Selbst hosten

Die Web-App ist ein Ordner mit Dateien und läuft auf jedem Webspace, ohne
Datenbank, PHP oder Rewrite-Regeln (die Seiten stehen im Anker der Adresse):

```bash
flutter build web --release --no-web-resources-cdn --base-href /kompakt/
```

`--base-href` ist das Verzeichnis auf dem Webspace. Danach den **Inhalt** von
`build/web/` per FTP oder SFTP hochladen. Andere Quellen setzt man beim Bauen:

| `--dart-define` | Wirkung |
| --- | --- |
| `KALKAR_API_BASE_URL` | Backend für Warnungen, Pollen, Ratssitzungen, Straßen, Apotheken, Bus live, Meldungen |
| `KALKAR_MAP_BASE_URL` | Kacheln und Schriften der Karte |

Wer die App selbst betreibt, trägt sein eigenes Impressum und seine
Datenschutzerklärung ein (`lib/features/info/about.dart`).

## Woher die Daten kommen

| Weg | Was | Warum so |
| --- | --- | --- |
| Dateien der App (`assets/seed/*.json`) | Abfallkalender, Termine (Schnappschuss), Rathaus und Infos, Hofläden, Geschäfte, Lokale, Vereine, Ortsteile, Parkplätze, Fahrplan, Ferien, Orte der Karte | ändern sich selten; laufen auch ohne Backend |
| direkt aus der App | Wetter und Vorhersage (Bright Sky, DWD), Rheinpegel (PEGELONLINE) | die Dienste erlauben CORS |
| Backend (Supabase Edge Function, `supabase/functions/kalkar-kompakt`) | NINA, DWD-Pollen, Ratsportal, Vereins-iCal, Amtsblatt, Pfarrei, Straßen.NRW (Mobilithek, mit Zertifikat), Autobahn, Apotheken, VRR live, Meldungen | die Quellen senden kein CORS, Straßen.NRW braucht ein Zertifikat, Meldungen eine Datenbank, und der VRR erlaubt nur Live-Abfragen |

Live-Antworten hält die App kurz im Speicher und die letzte gute Antwort auf
dem Gerät (`shared_preferences`); fällt eine Quelle aus, zeigt sie den letzten Stand
mit Uhrzeit. Ebenda liegen Ortsteil, Bezirk, gemerkte Termine, Sprache und
Darstellung; nichts davon verlässt das Gerät. Quellen und Lizenzen:
[`docs/daten.md`](docs/daten.md).

## Entwickeln

Flutter 3.50.1:

```bash
flutter run
```

Vor jedem Push dieselben Prüfungen wie die CI (Ordnerstruktur, Texte, Format,
Analyse, Tests, Parser des Backends mit Node 24):

```bash
tool/release.sh verify --quick
```

Goldens entstehen auf dem Mac und laufen nicht in der CI:

```bash
flutter test test/golden
```

Das Aussehen kommt aus dem Paket [Horizont](https://github.com/regetskcob/horizont)
(fester Tag in `pubspec.yaml`).

## Dokumentation

| Datei | Thema |
| --- | --- |
| [docs/architektur.md](docs/architektur.md) | Aufbau der App, Entscheidungen |
| [docs/daten.md](docs/daten.md) | Quellen, Lizenzen, Daten erneuern |
| [docs/betrieb.md](docs/betrieb.md) | Veröffentlichen, Backend, Moderation |
| [docs/tests.md](docs/tests.md) | was geprüft ist, automatisch und von Hand |

## Mitmachen

Fehlt etwas oder stimmt etwas nicht? In den Apps geht das unter Einstellungen,
„Feedback geben“, hier als
[Issue](https://github.com/Kalkar-IT-Solutions/kompakt/issues). Änderungen gern
als Pull Request; vorher `tool/release.sh verify --quick` laufen lassen.

Wer die App für einen anderen Ort bauen möchte: Alles Örtliche steht in
`assets/seed/`, die Abfragen im Backend in `supabase/functions/kalkar-kompakt/`.

## Lizenz

- **Quelltext:** [MIT](LICENSE).
- **Daten** in `assets/seed/` und `tool/seed/research/` gehören nicht zur MIT-Lizenz.
  Sie stehen unter der Lizenz ihrer Quelle, zum Beispiel OpenStreetMap unter der
  ODbL. Einige Quellen nennen keine Lizenz; wer deren Daten selbst nutzen möchte,
  fragt dort nach. Welche Quelle wozu gehört und was erlaubt ist, steht in
  [`assets/seed/quellen.json`](assets/seed/quellen.json), in der App unter
  „Quellen“ und auf [kalkar-it.de/kompakt](https://kalkar-it.de/kompakt/).
- **Name und Zeichen** „Kalkar Kompakt“ stehen für diese App. Eigene Fassungen
  bitte unter eigenem Namen veröffentlichen.

Die App bleibt kostenlos. Wer sie unterstützen möchte, kann in den Apps unter
Einstellungen ein Trinkgeld geben oder
[einen Kaffee ausgeben](https://buymeacoffee.com/regetskcob).

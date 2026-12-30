# Daten und Quellen

Stand der Recherche: 26. und 27.10.2026. Jede Seed-Datei nennt ihre Quellen. Die offenen
Auszüge (OpenStreetMap, Bundesnetzagentur, RVR) liegen unter `tool/seed/research/`; die
eigene Recherche zu Ortsteilen und Terminen (`ortsteile.json`, `events.json`) nicht, weil sie private
Kontaktdaten enthält. `build_ortsteile.py` braucht sie daneben.

Was die App unter „Quellen“ und die Landingpage zeigen, steht in
`assets/seed/quellen.json`: Weg, Lizenz und ob andere die Daten nutzen dürfen.

## Live (über das Backend)

| Weg | Quelle | Lizenz/Erlaubnis | Hinweis |
| --- | --- | --- | --- |
| `/nina/dashboard/051540000000.json` | NINA (BBK), Kreis Kleve | öffentliche API | warnung.bund.de schickt kein Zwischenzertifikat; die Function führt es in `certs.ts` |
| `/dwd/pollen.json` | DWD Pollenflug-Gefahrenindex | DWD Open Data | Teilregion 41, geografisch zugeordnet |
| `/council.json` | iCal des Ratsportals ris.kalkar.de | öffentlicher Feed | |
| `/gazette.json` | Ausgabenliste abi.kalkar.de | öffentliche Seite | |
| `/club-events.json` | iCal grieth.eu, Musikverein, Schützen Hönnepel | robots.txt erlaubt | |
| `/parish-news.json` | RSS und Startseite katholisch-kalkar.de | robots.txt erlaubt, 5 s Abstand | nur Titel, Tag, Link |
| `/roads.json` | Straßen.NRW über die Mobilithek (Arbeitsstellen, Umleitungen, VIZ.NRW), Autobahn GmbH (A3, A57), KKB-Feed (Kreis Kleve), `roads.ts` | Straßen.NRW: DL-DE Zero 2.0; Autobahn: GeoNutzV, Namensnennung; KKB nur Titel und Link | Straßen.NRW im Umkreis 15 km, mit Strecke (`line`, `[lat, lon]`), Umleitung und `source`; Autobahnen 25 km. 15 min Cache. Sperrungen in Kalkar von Hand in `roads.ts`; ein Eintrag fällt weg, wenn Straßen.NRW dieselbe Straße zur selben Zeit meldet |
| `/departures/<Haltestelle>.json` | VRR EFA (openservice.vrr.de) | Nutzungsvereinbarung API des VRR: nur Live-Abfragen, Quelle „VRR“ und „ohne Gewähr“ | nur die 13 Haltestellen in `STOPS`, 60 s Cache |
| `/wetter-niederrhein.json` | wetter-niederrhein.de (Hubert Reyers) | nur Stand der letzten/nächsten Aktualisierung, kein Text | Link auf Wetter & Rhein; den Text in der App nur mit seiner Zustimmung |
| `/pharmacies.json` | Apothekerkammer Nordrhein, XML-Export | zum Einbinden angeboten, keine Lizenz genannt | drei nächste Apotheken, Wechsel um 9 Uhr |
| – | Bright Sky (DWD: Messwerte und MOSMIX-Vorhersage für Kalkar), PEGELONLINE (WSV) | Open Data | direkt aus der App |

## Von Nutzern gemeldet

Termine, Sperrungen in Kalkar und Vereine, die Nutzer melden und andere
bestätigen (`/reports`, `/community.json`, Tabellen `kompakt_reports` und
`kompakt_votes`). Sie stehen mit dem Hinweis „von Nutzern gemeldet“ neben den
Quellen; ein Termin, den eine Quelle schon hat, wird nicht doppelt gezeigt.
Unangemessene Einträge lassen sich melden (`/reports/flag`, `kompakt_flags`)
und für das eigene Gerät ausblenden (nur dort gespeichert).
Moderation: `docs/betrieb.md`.

## Im App-Paket (`assets/seed/`)

| Datei | Inhalt | Grenzen |
| --- | --- | --- |
| `waste.json` | Abfallkalender 2026 (ab 26.10.) und 2027, zwei Bezirke, alle Straßen | aus den PDFs der Stadt; 2026 abgeglichen mit dem ICS von abfall.io, 2027 von Hand gelesen und mit einer Auswertung der Symbole verglichen. Altpapier und Gelbe Tonne gelten für beide Bezirke, auch wenn das PDF 2027 das nicht dazuschreibt; endet am 31.12.2027 |
| `events.json` | Veranstaltungen kalkar.de, Orts- und Vereinsseiten | Schnappschuss; Ratssitzungen und Vereinskalender kommen live dazu |
| `info.json` | Notfall, Rathaus, Tourist-Info, Bücherei, Wertstoffhof Moyland, Baden, Fähren, Amtsblatt, Links | Öffnungszeiten strukturiert für „jetzt geöffnet“; Moyland nach KKA (die Stadt nennt 16:30/12:30) |
| `hoflaeden.json` | 14 Hofläden, Automaten und Selbstbedienung (6 in Kalkar, 8 in der Nähe bis Uedem, Sonsbeck und Bedburg-Hau) | OpenStreetMap (ODbL, Namensnennung in der App), Landwirtschaftskammer NRW, Genussregion Niederrhein, Websites der Höfe; Stand 27.10.2026, keine Zeiten für 2026 von den Höfen bestätigt |
| `orte.json` | Koordinaten für die Karte: Kirchen, Märkte, Veranstaltungsorte, Haltestellen, Sperrungen | Nominatim/OpenStreetMap (ODbL), VRR; `tool/seed/geocode_places.py` |
| `umgebung.json` | 47 Museen und Sehenswürdigkeiten in Kalkar und Umgebung | OpenStreetMap (ODbL), Wikidata (CC0), Websites der Häuser; Beschreibungen eigene |
| `geschaefte.json` | 9 Geschäfte in Kalkar: Supermärkte, Bäckereien, Metzgerei, Drogerie | Lage aus OpenStreetMap (ODbL), Zeiten und Adressen von den Seiten der Geschäfte (`tool/seed/research/geschaefte.json`), Stand 27.10.2026. Feste Zeiten nur mit Quelle beim Geschäft: bei REWE, Lidl, ALDI und Bröd'je widersprechen sich die Quellen, dort steht nur der Link |
| `gastro.json` | 27 Restaurants, Cafés, Imbisse und Kneipen in Kalkar | Lage aus OpenStreetMap (ODbL), Adressen aus der Gastronomie-Liste von kalkar.de, Zeiten von den Seiten der Lokale; nur wo das Lokal keine nennt, aus OSM bei Prüfung ab 2025. Sechs Lokale fehlen in OSM (`manual:` in `tool/seed/research/gastro.json`) |
| `sport.json` | 23 Sportanlagen, Hallen und Vereinsgelände (Fußball, Schießsport, Reiten, Golf, Segeln, Tauchen, Freibad …) | OpenStreetMap (ODbL), `tool/seed/build_sport.py`; Zeichen je Sportart (Horizont v0.8.13) |
| `alltag.json` | 195 Orte für den Alltag: Kinder & Schule, Gesundheit, Alltag (Bank, Post, Tanken, Laden, Toiletten, Glascontainer), Freizeit, Übernachten, weitere Geschäfte | OpenStreetMap (ODbL), `tool/seed/build_alltag.py`; Zeiten wie in OSM, ungeprüft. Ärzte sind in OSM lückenhaft (2 Praxen). Ladesäulen aus dem Register der Bundesnetzagentur (NOW GmbH, CC BY 4.0, über die Mobilithek; Auszug in `tool/seed/research/bnetza_ladesaeulen_kalkar.csv`), 20 Orte mit Leistung |
| `umgebung_orte.json` | 260 Orte rund um Kalkar: Lokale, Freizeit, Sport und Übernachten bis 9 km vom Markt (Moyland, Louisendorf, Marienbaum, Uedem, Rees …) und an der Xantener Südsee; Sehenswertes und Museen im ganzen Kartenbereich: Lokale, Freizeit, Sport, Übernachten, Sehenswertes, Museen | OpenStreetMap (ODbL) und für den Kreis Wesel der Regionalverband Ruhr („POI“, Mobilithek, dl-de/by-2-0), `tool/seed/build_umgebung.py`. Nur Karte, Zeiten wie in OSM, ungeprüft |
| `ferien.json` | Schulferien NRW bis Ostern 2028 | Schulministerium NRW; bewegliche Ferientage fehlen. Feiertage rechnet `lib/core/holidays.dart` |
| `ortsteile.json` | 13 Ortsteile, Kirchen, Pfarreien, Märkte, Treffpunkte, 88 Vereine | Vereine ohne Privatpersonen |
| `streets.json` | Straße → Ortsteil | Straßenschlüssel Kreis Kleve, dl-de/zero-2-0 |
| `parking.json` | 21 öffentliche Parkplätze (Name, P-Nummer, Plätze, Gebühr, Behindertenplätze, soweit eingetragen) | OpenStreetMap (ODbL, Namensnennung in der App), Stand 27.10.2026. Ohne Belegung: Die misst in Kalkar niemand öffentlich, auch nicht in der Mobilithek. Die Stadt hat keine eigene Parkplatzseite; die P-Nummern (P2, P3, P6, P9) stehen nur in OSM |
| `timetable.json` | Bus-Abfahrten nach Fahrplan an den 12 Ortsteil-Haltestellen | Soll-Fahrplandaten VRR (GTFS, CC BY 4.0, Namensnennung „VRR“), über die Mobilithek gefunden; gilt bis 28.02.2027. Nur wenn `/departures/` nicht antwortet, ohne Echtzeit |

Erneuern: `python3 -I tool/seed/build_ortsteile.py tool/seed/research assets/seed`.

Geschäfte erneuern: die Overpass-Abfrage aus `tool/seed/build_geschaefte.py` nach
`tool/seed/research/osm_geschaefte.json` laden, `research/geschaefte.json` nachziehen, dann
`python3 -I tool/seed/build_geschaefte.py tool/seed/research assets/seed`.

Umgebung erneuern (die App ist für Kalkar: bis 9 km und die Südsee, Sehenswertes und Museen regional; Hofläden
weiter weg pflegt `hoflaeden.json`): Overpass-Abfrage mit `[bbox:51.62,6.10,51.86,6.52]` (Arten wie in
`tool/seed/build_umgebung.py`) nach `research/osm_umgebung.json`, Orte nach
`research/osm_orte_umgebung.json`, RVR-Auszug nach `research/rvr_poi_umgebung.csv`, dann
`python3 -I tool/seed/build_umgebung.py tool/seed/research assets/seed`.

Lokale erneuern: Overpass-Abfrage aus `tool/seed/build_gastro.py` nach
`tool/seed/research/osm_gastro.json`, `research/gastro.json` nachziehen (auch die Liste
kalkar.de/gastronomie/a-z/all), dann
`python3 -I tool/seed/build_gastro.py tool/seed/research assets/seed`.

Parkplätze erneuern: die Overpass-Abfrage in `tool/seed/build_parking.py` (Kopf) nach
`tool/seed/research/osm_parking.json` laden, dann
`python3 -I tool/seed/build_parking.py tool/seed/research assets/seed`.

Fahrplan erneuern (nach jedem Fahrplanwechsel, spätestens vor `validUntil`): das
neueste `google_transit.zip` des Datensatzes „Soll-Fahrplandaten VRR“ auf
opendata-oepnv.de entpacken, dann
`python3 -I tool/seed/build_timetable.py <entpackter Ordner> assets/seed`.

## Mobilithek

Konto der Organisation „Kalkar IT Solutions“ seit 27.10.2026. Abos (Stand 27.10.2026):

| Angebot | ID | Lizenz | Stand |
| --- | --- | --- | --- |
| LVZ.NRW Arbeitsstellen im nachgeordneten Netz | 648508602333433856 | DL-DE Zero 2.0 | aktiv bis 31.10.2027, in `/roads.json` |
| LVZ.NRW Umleitungen von Arbeitsstellen | 648509554457178112 | DL-DE Zero 2.0 | aktiv bis 31.10.2027, in `/roads.json` |
| LVZ.NRW Verkehrsinformationen der VIZ.NRW, Gesamtdatensatz | 648512079906336768 | DL-DE Zero 2.0 | aktiv bis 31.10.2027, in `/roads.json` (ohne Autobahnen) |
| DELFI-Realtime GTFS-RT Trip Updates | 858688352316981248 | CC BY-SA | aktiv, noch nicht angebunden |

Abruf im Pull-Verfahren mit dem Maschinenzertifikat der Organisation: Port 8443,
`https://mobilithek.info:8443/mobilithek/api/v1.0/subscription/<Abo>/clientPullService?subscriptionID=<Abo>`.
Zertifikat und Schlüssel liegen als PEM in den Secrets `MOBILITHEK_CERT` und
`MOBILITHEK_KEY` der Function (nie im Repo, siehe `docs/betrieb.md`). Fehlen sie, fehlt
nur Straßen.NRW in `/roads.json`. Die Feeds sind DATEX II v2 und groß (Arbeitsstellen
rund 12 MB, gzip 1,2 MB); die Function liest nur, was im Umkreis liegt. GTFS-RT passt zu den IDs des DELFI-GTFS, nicht des VRR-GTFS;
wer es anbindet, baut den Seed aus dem DELFI-Datensatz. Parkdaten gibt es für Kalkar
in der Mobilithek keine; die Lage der Parkplätze kommt aus OSM (`parking.json`).

## Bewusst nicht angebunden

- **Gottesdienstzeiten** (Kaplan, Bistum Münster): robots.txt verbietet
  jedes Auslesen. Die App verlinkt die Seiten der Pfarreien.
- **abfall.io**: undokumentierte Schnittstelle hinter dem Widget-Schlüssel
  von Schönmackers; nur mit Zustimmung von Schönmackers oder über eine
  offizielle Schnittstelle.
- **Webcam der Stadt**: erst mit Zustimmung der Stadt (Impressum).
- **Veranstaltungskalender kalkar.de**: kein Feed.
- **Baustellen auf Gemeindestraßen**: Straßen.NRW meldet Bundes-, Landes- und
  Kreisstraßen, Kalkars eigene Straßen fehlen. Die pflegt `roads.ts` weiter von Hand. Der
  WFS von verkehr.nrw verbietet die Nutzung.
- **Apotheken über aponet.de/apotheken.de**: Nutzungsbedingungen verbieten es.
- **Hallenbad**: Kalkar hat keins.

## Offene Punkte

- Haltestellen-Verlegung (Markt, Altkalkarer Straße → Fachmarktzentrum bis
  29.01.2027) steht von Hand in `stopClosures`
  (`lib/features/transit/departures.dart`): Der VRR-Fahrplan enthält sie
  nicht. Nach Ende der Baustelle Eintrag entfernen.
- `roads.ts`: Enddaten sind Schätzungen der Quellen; bei Änderungen nachtragen. Meldet
  Straßen.NRW eine Sperrung nur als Arbeitsstelle, übernimmt der Bericht Sperrung, Text, Link
  und Ortsteile aus dem Eintrag; den Eintrag erst löschen, wenn Straßen.NRW die Sperrung führt.
- Von Hand gepflegte Sperrungen haben in `orte.json` einen Punkt und eine `line` (gesperrter
  Abschnitt) mit Quelle in `lineSource`.
- Der Abfallkalender endet am 31.12.2027, der Fahrplan am 28.02.2027: vorher erneuern.
- Mobilithek-Abos und Maschinenzertifikat laufen am 31.10.2027 ab: vorher verlängern und die
  Secrets neu setzen.

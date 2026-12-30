# Karte: Kacheln erneuern

Die Karte zeigt eigene Vektorkacheln (OpenMapTiles-Schema, Zoom 0–14) für
6,10–6,52 °O / 51,62–51,86 °N. Sie liegen mit den Glyphen in der Landing-Page
unter `static/karte/` (ausgeliefert als `https://kalkar-it.de/karte/`); die
App liest sie über `kalkarMapBaseUrl` (`lib/features/map/map_style.dart`).
Den Stil baut die App selbst aus den Horizont-Farben.

Etwa zweimal im Jahr neu erzeugen (Java 21, z. B. `brew install openjdk@21`):

```bash
mkdir -p ~/tmp/karte && cd ~/tmp/karte
curl -LO https://github.com/onthegomap/planetiler/releases/download/v0.10.2/planetiler.jar
curl -L -o region.osm.pbf https://download.geofabrik.de/europe/germany/nordrhein-westfalen/duesseldorf-regbez-latest.osm.pbf
java -Xmx6g -jar planetiler.jar --osm_path=region.osm.pbf --download \
  --bounds=6.10,51.62,6.52,51.86 --maxzoom=14 --tile_compression=none \
  --languages=de,en,nl --output="out/kalkar?format=files" --force
```

Dann `out/kalkar/` nach `landing-page/static/karte/kalkar/` kopieren (alte
Kacheln vorher entfernen) und dort einen PR öffnen. Glyphen (Noto Sans,
OFL) kommen aus `protomaps/basemaps-assets` (`fonts/`, Bereiche 0-255,
256-511, 8192-8447) und ändern sich nicht.

Koordinaten der Orte (Kirchen, Märkte, Veranstaltungsorte, Haltestellen):
`python3 -I tool/seed/geocode_places.py` schreibt `assets/seed/orte.json`.

Lizenzen: Kartendaten © OpenStreetMap-Mitwirkende, ODbL; die App zeigt die
Nennung auf der Karte. Planetiler Apache-2.0, MapLibre GL JS BSD-3-Clause
(`web/maplibre/`), MapLibre Native BSD-2-Clause.

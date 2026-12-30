"""Coordinates for the map: writes assets/seed/orte.json.

Places come from the seeds (churches and markets in ortsteile.json, event
places in events.json), the bus stops in lib/features/transit/departures.dart
and the hand-kept closures in supabase/functions/kalkar-kompakt/roads.ts.
Addresses are geocoded once with Nominatim (OpenStreetMap, ODbL): one
request a second, an own User-Agent, results cached in the output so a
second run asks only for new places. Bus stops come from the VRR stop
finder in WGS84.

  python3 -I tool/seed/geocode_places.py
"""
from __future__ import annotations

import json
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/seed/orte.json"
AGENT = "Kalkar Kompakt map seed (kalkar-it.de/kompakt, hi@kalkar-it.de)"
# The map's area; anything geocoded outside is dropped.
BOX = (6.10, 51.62, 6.52, 51.86)


def get(url: str) -> object:
    req = urllib.request.Request(url, headers={"User-Agent": AGENT})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def nominatim(query: str) -> tuple[float, float] | None:
    url = "https://nominatim.openstreetmap.org/search?" + urllib.parse.urlencode(
        {"q": query, "format": "jsonv2", "limit": 1, "countrycodes": "de",
         "viewbox": f"{BOX[0]},{BOX[3]},{BOX[2]},{BOX[1]}", "bounded": 1}
    )
    time.sleep(1.1)
    hits = get(url)
    if not hits:
        return None
    lat, lon = float(hits[0]["lat"]), float(hits[0]["lon"])
    inside = BOX[0] <= lon <= BOX[2] and BOX[1] <= lat <= BOX[3]
    return (round(lat, 5), round(lon, 5)) if inside else None


def stop(stop_id: str) -> tuple[float, float] | None:
    url = (
        "https://openservice.vrr.de/openservice/XML_STOPFINDER_REQUEST?"
        + urllib.parse.urlencode({
            "outputFormat": "rapidJSON", "version": "10.4.18.18",
            "type_sf": "any", "name_sf": stop_id,
            "coordOutputFormat": "WGS84[dd.ddddd]",
        })
    )
    for loc in get(url).get("locations", []):
        coord = loc.get("coord")
        if coord and loc.get("id", "").startswith(stop_id):
            return (round(coord[0], 5), round(coord[1], 5))
    return None


STREET = re.compile(
    r"([A-ZÄÖÜ][\wäöüß.\-' ]*?(?:straße|str\.|weg|platz|markt|dick|wall|ring|allee|gasse)"
    r"\s+\d+\s?\w?)",
)


def queries_for(place: str) -> list[str]:
    """`Burg Boetzelaer Reeser Straße 247 47546 Kalkar` as Nominatim may
    read it: the whole text, the street and number, each comma part."""
    text = re.sub(r"\(.*?\)", "", place)
    text = re.sub(r"^(Start|Treffpunkt):\s*", "", text).strip(" ,")
    town = "Kalkar"
    m = re.search(r"\d{5}\s+([\wäöüß\-]+)", text)
    if m:
        town = m.group(1)
    out = [text if (town in text) else f"{text}, Kalkar"]
    street = STREET.search(text)
    if street:
        out.append(f"{street.group(1)}, {town}")
    for part in text.split(","):
        part = part.strip()
        if part and not re.fullmatch(r"\d{5}.*|Kalkar", part):
            out.append(f"{part}, {town}")
    return list(dict.fromkeys(out))


def main() -> None:
    old = json.loads(OUT.read_text())["places"] if OUT.exists() else {}
    wanted: dict[str, str] = {}
    seed = json.loads((ROOT / "assets/seed/ortsteile.json").read_text())
    for parish in seed["parishes"]:
        for c in parish.get("churches", []):
            if c.get("address"):
                wanted[f"kirche:{c['name']}"] = f"{c['address']}, 47546 Kalkar"
    for m in seed["markets"]:
        if m.get("place"):
            wanted[f"ort:{m['place']}"] = m["place"]
    events = json.loads((ROOT / "assets/seed/events.json").read_text())
    for e in events["events"]:
        if e.get("place"):
            wanted[f"ort:{e['place']}"] = e["place"]

    places: dict[str, dict] = {}
    for key, query in sorted(wanted.items()):
        if key in old:
            places[key] = old[key]
            continue
        for q in queries_for(query) if key.startswith("ort:") else [query]:
            try:
                hit = nominatim(q)
            except Exception as error:  # noqa: BLE001 - one place may fail
                print("failed", key, error, file=sys.stderr)
                break
            if hit:
                places[key] = {"lat": hit[0], "lon": hit[1], "query": q}
                break
        else:
            print("not found", key, file=sys.stderr)

    stops = re.findall(r"BusStop\('(de:05154:\d{5})'",
                       (ROOT / "lib/features/transit/departures.dart").read_text())
    for s in stops:
        key = f"haltestelle:{s}"
        if key in old:
            places[key] = old[key]
            continue
        hit = stop(s)
        if hit:
            places[key] = {"lat": hit[0], "lon": hit[1], "query": s}

    # The hand-kept closures, placed by hand (roads.ts names their source).
    places["sperrung:Kalkar|Altkalkarer Straße (Altkalkarer Tor)"] = {
        "lat": 51.73692, "lon": 6.29068, "query": "Altkalkarer Straße / Wall"}
    places["sperrung:K12|Zum Wisseler See, Wissel"] = {
        "lat": 51.7561, "lon": 6.3009, "query": "Zum Wisseler See, Wissel"}

    OUT.write_text(json.dumps({
        "comment": "Koordinaten für die Karte. Adressen über Nominatim (OpenStreetMap, ODbL), Haltestellen aus der VRR-Auskunft, Sperrungen von Hand. Erneuern: python3 -I tool/seed/geocode_places.py",
        "places": dict(sorted(places.items())),
    }, ensure_ascii=False, indent=1) + "\n")
    print(len(places), "places")


if __name__ == "__main__":
    main()

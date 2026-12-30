"""Builds the food and drink seed of Kalkar Kompakt.

    python3 -I tool/seed/build_gastro.py tool/seed/research assets/seed

Reads research/osm_gastro.json (Overpass, `out tags center`: amenity=
restaurant, cafe, fast_food, biergarten, pub, ice_cream, bar inside Kalkar;
© OpenStreetMap contributors, ODbL) and research/gastro.json (per OSM id
what the places' own pages say, or `skip` with a reason), writes
assets/seed/gastro.json. Only places in the research are listed; hours only
from the places themselves (or OSM when checked since 2025, see note).
Places missing from OSM have a `manual:` key and their own lat/lon (house
number from Nominatim); they should be added to OSM some day.

Overpass query:

    area["name"="Kalkar"]["boundary"="administrative"]["admin_level"="8"]->.a;
    nwr["amenity"~"^(restaurant|cafe|fast_food|biergarten|pub|ice_cream|bar)$"](area.a);
    out tags center;
"""
import json, sys
R, OUT = sys.argv[1], sys.argv[2]
osm = {f"{e['type']}/{e['id']}": e for e in json.load(open(f'{R}/osm_gastro.json'))['elements']}
research = json.load(open(f'{R}/gastro.json'))
KINDS = {'restaurant', 'cafe', 'imbiss', 'kneipe', 'eiscafe', 'biergarten'}

places = []
for ref, r in research['places'].items():
    if r.get('skip'):
        continue
    if ref.startswith('manual:'):
        c = {'lat': r['lat'], 'lon': r['lon']}
    else:
        e = osm.get(ref)
        if e is None:
            sys.exit(f'{ref} is not in osm_gastro.json')
        c = e.get('center') or {'lat': e['lat'], 'lon': e['lon']}
    if r['kind'] not in KINDS:
        sys.exit(f"{ref}: unknown kind {r['kind']}")
    website = r.get('website')
    place = {
        'name': r['name'],
        'kind': r['kind'],
        'ortsteil': r['ortsteil'],
        'address': r.get('address'),
        'lat': round(c['lat'], 5), 'lon': round(c['lon'], 5),
        'products': [r['cuisine']] if r.get('cuisine') else [],
        'hoursText': r.get('hoursText'),
        'hours': r.get('hours'),
        'season': r.get('season'),
        'website': website if website and website.startswith('https://') else None,
        'instagram': r.get('instagram'),
        'facebook': r.get('facebook'),
        'phone': r.get('phone'),
        'osm': None if ref.startswith('manual:') else ref,
        'sources': r.get('sources', []) + ([] if ref.startswith('manual:') else [f'https://www.openstreetmap.org/{ref}']),
    }
    places.append({k: v for k, v in place.items() if v not in (None, [], '')})

places.sort(key=lambda p: p['name'].lower())
with open(f'{OUT}/gastro.json', 'w', encoding='utf-8') as f:
    json.dump({
        'comment': 'Restaurants, Cafés, Imbisse und Kneipen in Kalkar. Lage aus OpenStreetMap (© OpenStreetMap-Mitwirkende, ODbL), Angaben und Zeiten von den Seiten der Lokale (research/gastro.json).',
        'retrievedAt': research['retrievedAt'],
        'license': 'Lage aus OpenStreetMap, ODbL; Namensnennung in der App.',
        'shops': places,
    }, f, ensure_ascii=False, indent=1)
for p in places:
    print(p['kind'], '|', p['name'], '|', p['ortsteil'], '|', p.get('hoursText', '–'), '|', p.get('website', '–'))
print(len(places), 'listed,', sum(1 for r in research['places'].values() if r.get('skip')), 'skipped')

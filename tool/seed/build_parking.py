"""Builds the parking seed of Kalkar Kompakt from OpenStreetMap.

    python3 -I tool/seed/build_parking.py tool/seed/research assets/seed

Reads research/osm_parking.json (Overpass, `out geom tags`: amenity=parking,
place nodes and named roads inside Kalkar; © OpenStreetMap contributors,
ODbL) and assets/seed/streets.json, writes assets/seed/parking.json.

Keeps public car parks (access yes/permissive/unset), not spaces along the
street, that have a name, a P number, at least 10 spaces or at least 500 m².
Each gets the nearest named road (for a name and the Ortsteil via the
district's street table) and the facts OSM has: spaces, fee, disabled
spaces. Refresh the research with this Overpass query (`out geom tags`):

    area["name"="Kalkar"]["boundary"="administrative"]["admin_level"="8"]->.a;
    (nwr["amenity"="parking"](area.a);
     node["place"~"^(town|village|hamlet|suburb|neighbourhood|locality|isolated_dwelling)$"](area.a);
     way["highway"]["name"](area.a););
"""
import json, math, sys
R, OUT = sys.argv[1], sys.argv[2]
raw = json.load(open(f'{R}/osm_parking.json'))
streets = json.load(open(f'{OUT}/streets.json'))['streets']
PLACES = {'Kalkar': 'kalkar', 'Appeldorn': 'appeldorn', 'Bylerward': 'bylerward', 'Emmericher Eyland': 'emmericher-eyland',
          'Grieth': 'grieth', 'Hanselaer': 'hanselaer', 'Hönnepel': 'hoennepel', 'Kehrum': 'kehrum',
          'Neulouisendorf': 'neulouisendorf', 'Niedermörmter': 'niedermoermter', 'Wissel': 'wissel'}

LAT0 = 51.74
def xy(lat, lon): return (lon * 111320 * math.cos(math.radians(LAT0)), lat * 110540)
def dist(a, b): return math.hypot(a[0] - b[0], a[1] - b[1])
def seg_dist(p, a, b):
    (px, py), (ax, ay), (bx, by) = p, a, b
    dx, dy = bx - ax, by - ay
    t = 0 if dx == dy == 0 else max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)
def area(pts):
    return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(pts, pts[1:] + pts[:1]))) / 2

roads, places, lots = [], [], []
for e in raw['elements']:
    t = e.get('tags', {})
    if t.get('amenity') == 'parking':
        lots.append(e)
    elif e['type'] == 'node' and t.get('name') in PLACES and t.get('place') in ('town', 'village', 'hamlet', 'neighbourhood'):
        places.append((PLACES[t['name']], xy(e['lat'], e['lon'])))
    elif e['type'] == 'way' and 'highway' in t and 'name' in t and t['highway'] not in ('footway', 'path', 'cycleway', 'track'):
        roads.append((t['name'], [xy(g['lat'], g['lon']) for g in e['geometry']]))

def nearest_road(p):
    best = min(((min(seg_dist(p, a, b) for a, b in zip(pts, pts[1:])), name) for name, pts in roads if len(pts) > 1), default=(None, None))
    return best[1]
def ortsteil(p, road):
    """The road's Ortsteil from the street table; nearest place among its candidates, else nearest place."""
    candidates = streets.get(road or '', [])
    if len(candidates) == 1: return candidates[0]
    pool = [pl for pl in places if not candidates or pl[0] in candidates] or places
    return min(pool, key=lambda pl: dist(p, pl[1]))[0]

out = []
for e in lots:
    t = e['tags']
    if t.get('access', 'yes') not in ('yes', 'permissive', 'destination'): continue
    if t.get('parking') in ('street_side', 'lane', 'on_street'): continue
    if e['type'] == 'way':
        pts = [xy(g['lat'], g['lon']) for g in e['geometry']]
        m2 = area(pts) if e['geometry'][0] == e['geometry'][-1] else 0
        lat = sum(g['lat'] for g in e['geometry']) / len(e['geometry'])
        lon = sum(g['lon'] for g in e['geometry']) / len(e['geometry'])
    elif e['type'] == 'node':
        m2, lat, lon = 0, e['lat'], e['lon']
    else:
        continue
    cap = int(t['capacity']) if t.get('capacity', '').isdigit() else None
    ref = t.get('ref') or (t['name'].replace(' ', '') if t.get('name', '').replace(' ', '').upper() in [f'P{i}' for i in range(1, 20)] else None)
    name = None if t.get('name', '').replace(' ', '') == ref else t.get('name')
    if not (name or ref or (cap or 0) >= 10 or m2 >= 500): continue
    p = xy(lat, lon)
    road = nearest_road(p)
    dis = t.get('capacity:disabled')
    out.append({
        'osm': f"{e['type']}/{e['id']}",
        **({'ref': ref} if ref else {}),
        **({'name': name} if name else {}),
        **({'street': road} if road else {}),
        'ortsteil': ortsteil(p, road),
        'lat': round(lat, 5), 'lon': round(lon, 5),
        **({'spaces': cap} if cap else {}),
        **({'fee': t['fee'] == 'yes'} if t.get('fee') in ('yes', 'no') else {}),
        **({'disabledSpaces': int(dis)} if (dis or '').isdigit() else {}),
        **({'maxStay': t['maxstay']} if t.get('maxstay') else {}),
        'areaM2': round(m2),
    })

# P numbers first, then by size; several OSM areas with the same P number stay apart (each has its own entrance).
out.sort(key=lambda o: (o['ortsteil'] != 'kalkar', o['ortsteil'], 'ref' not in o, o.get('ref', ''), -(o.get('spaces') or o['areaM2'] / 25)))
with open(f'{OUT}/parking.json', 'w', encoding='utf-8') as f:
    json.dump({
        'comment': 'Öffentliche Parkplätze in Kalkar aus OpenStreetMap: mit Name, P-Nummer, mindestens 10 Plätzen oder 500 m². Straße ist die nächste benannte Straße, der Ortsteil kommt aus der Straßentabelle des Kreises. Keine Belegung, die misst in Kalkar niemand öffentlich.',
        'source': 'https://www.openstreetmap.org/', 'license': 'ODbL 1.0, © OpenStreetMap-Mitwirkende',
        'retrievedAt': raw['osm3s']['timestamp_osm_base'][:10], 'parking': out,
    }, f, ensure_ascii=False, indent=1)
for o in out: print(o['ortsteil'], o.get('ref', '-'), o.get('name', '-'), o.get('street'), o.get('spaces'), o.get('fee'), o['areaM2'])
print(len(out))

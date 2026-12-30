"""Builds the sport seed of Kalkar Kompakt from OpenStreetMap.

    python3 -I tool/seed/build_sport.py tool/seed/research assets/seed

Reads research/osm_sport.json (Overpass, `out tags center`: leisure=
sports_centre, sports_hall, stadium, pitch, golf_course, horse_riding,
marina, water_park … and anything with sport=* inside Kalkar; © OpenStreetMap
contributors, ODbL), research/osm_parking.json for the named roads and
places, and assets/seed/streets.json; writes assets/seed/sport.json.

Keeps club grounds and halls open to the public: sports centres, halls,
golf, riding, marinas, the lido and named clubs; a pitch only when it is
named and not one of the pitches of a ground already listed. Each gets a
sport word, the nearest named road and the Ortsteil.

Overpass query:

    area["name"="Kalkar"]["boundary"="administrative"]["admin_level"="8"]->.a;
    (nwr["leisure"~"^(pitch|sports_centre|stadium|track|swimming_pool|playground|golf_course|horse_riding|marina|water_park|sports_hall)$"](area.a);
     nwr["sport"](area.a););
    out tags center;
"""
import json, math, sys
R, OUT = sys.argv[1], sys.argv[2]
raw = json.load(open(f'{R}/osm_sport.json'))['elements']
geo = json.load(open(f'{R}/osm_parking.json'))['elements']
streets = json.load(open(f'{OUT}/streets.json'))['streets']
PLACES = {'Kalkar': 'kalkar', 'Appeldorn': 'appeldorn', 'Bylerward': 'bylerward', 'Emmericher Eyland': 'emmericher-eyland',
          'Grieth': 'grieth', 'Hanselaer': 'hanselaer', 'Hönnepel': 'hoennepel', 'Kehrum': 'kehrum',
          'Neulouisendorf': 'neulouisendorf', 'Niedermörmter': 'niedermoermter', 'Wissel': 'wissel'}
# German and English words for the sport; the first that matches wins.
SPORT = {'soccer': ('Fußball', 'Football'), 'tennis': ('Tennis', 'Tennis'), 'shooting': ('Schießsport', 'Shooting'),
         'equestrian': ('Reiten', 'Riding'), 'golf': ('Golf', 'Golf'), 'sailing': ('Segeln', 'Sailing'),
         'scuba_diving': ('Tauchen', 'Diving'), 'gymnastics': ('Turnen', 'Gymnastics'),
         'kampfsport': ('Kampfsport', 'Martial arts'), 'martial_arts': ('Kampfsport', 'Martial arts'),
         'model_aerodrome': ('Modellflug', 'Model flying'), 'swimming': ('Baden', 'Swimming'),
         'beachvolleyball': ('Beachvolleyball', 'Beach volleyball'), 'karting': ('Kart', 'Karting'),
         '10pin': ('Bowling', 'Bowling'), 'athletics': ('Leichtathletik', 'Athletics')}
LEISURE = {'golf_course': 'golf', 'horse_riding': 'equestrian', 'marina': 'sailing', 'water_park': 'swimming'}
NAMELESS = {'sports_hall': ('Sporthalle', 'Sports hall'), 'sports_centre': ('Sportanlage', 'Sports ground')}

LAT0 = 51.74
def xy(lat, lon): return (lon * 111320 * math.cos(math.radians(LAT0)), lat * 110540)
def seg_dist(p, a, b):
    (px, py), (ax, ay), (bx, by) = p, a, b
    dx, dy = bx - ax, by - ay
    t = 0 if dx == dy == 0 else max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)
roads, places = [], []
for e in geo:
    t = e.get('tags', {})
    if e['type'] == 'node' and t.get('name') in PLACES and t.get('place') in ('town', 'village', 'hamlet', 'neighbourhood'):
        places.append((PLACES[t['name']], xy(e['lat'], e['lon'])))
    elif e['type'] == 'way' and 'highway' in t and 'name' in t and t['highway'] not in ('footway', 'path', 'cycleway', 'track'):
        roads.append((t['name'], [xy(g['lat'], g['lon']) for g in e['geometry']]))
def nearest_road(p):
    return min(((min(seg_dist(p, a, b) for a, b in zip(pts, pts[1:])), n) for n, pts in roads if len(pts) > 1))[1]
def ortsteil(p, road):
    candidates = streets.get(road, [])
    if len(candidates) == 1: return candidates[0]
    pool = [pl for pl in places if not candidates or pl[0] in candidates] or places
    return min(pool, key=lambda pl: math.dist(p, pl[1]))[0]

out, grounds = [], []
for e in raw:
    t = e['tags']
    leisure, name = t.get('leisure'), t.get('name')
    if t.get('access') in ('private', 'military', 'no'): continue
    if leisure in ('playground', 'park', 'slipway', 'outdoor_seating', 'track', 'swimming_pool'): continue
    if leisure == 'pitch' and (not name or name in ('Aschenplatz', 'Rasenplatz', 'Reitplatz')): continue
    if leisure is None and not name: continue
    if leisure not in ('sports_centre', 'sports_hall', 'stadium', 'pitch', 'golf_course', 'horse_riding', 'marina', 'water_park', None): continue
    c = e.get('center') or {'lat': e['lat'], 'lon': e['lon']}
    p = xy(c['lat'], c['lon'])
    # A named pitch or club node close to a listed ground belongs to it.
    if leisure in ('pitch', None) and any(math.dist(p, g) < 120 for g in grounds): continue
    keys = [s.strip() for s in t.get('sport', '').split(';') if s.strip()] + [LEISURE.get(leisure, '')]
    words = next((SPORT[k] for k in keys if k in SPORT), None)
    if not name:
        name = NAMELESS[leisure][0] if leisure in NAMELESS else None
        if not name: continue
    road = nearest_road(p)
    out.append({k: v for k, v in {
        'name': name, 'category': 'sport',
        'description': words[0] if words else None, 'description_en': words[1] if words else None,
        'sport': next((k for k in keys if k in SPORT), None),
        'type': next((k for k in keys if k in SPORT), None),
        'address': f'{road}, 47546 Kalkar', 'ortsteil': ortsteil(p, road),
        'website': t.get('website') if (t.get('website') or '').startswith('https://') else None,
        'lat': round(c['lat'], 5), 'lon': round(c['lon'], 5), 'osm': f"{e['type']}/{e['id']}",
    }.items() if v is not None})
    if leisure in ('sports_centre', 'stadium', 'golf_course', 'horse_riding', 'water_park', 'marina'):
        grounds.append(p)

out.sort(key=lambda s: (s['ortsteil'], s['name']))
with open(f'{OUT}/sport.json', 'w', encoding='utf-8') as f:
    json.dump({'comment': 'Sportanlagen, Hallen und Vereinsgelände in Kalkar aus OpenStreetMap; Straße ist die nächste benannte Straße.',
               'source': 'https://www.openstreetmap.org/', 'license': 'ODbL 1.0, © OpenStreetMap-Mitwirkende',
               'retrievedAt': json.load(open(f'{R}/osm_sport.json'))['osm3s']['timestamp_osm_base'][:10],
               'places': out}, f, ensure_ascii=False, indent=1)
for s in out: print(s['ortsteil'], '|', s['name'], '|', s.get('description', '–'), '|', s['address'])
print(len(out))

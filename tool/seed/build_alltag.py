"""Builds the everyday places of Kalkar Kompakt from OpenStreetMap.

    python3 -I tool/seed/build_alltag.py tool/seed/research assets/seed

Reads research/osm_alltag.json (Overpass, `out tags center`; © OpenStreetMap
contributors, ODbL), research/osm_parking.json for named roads and places,
and assets/seed/streets.json; writes assets/seed/alltag.json with one
category per place for the map's filters:

    kids      Kinder & Schule: Kitas, Schulen, Spielplätze
    health    Gesundheit: Apotheken, Ärzte, Krankenhaus, Tierarzt, Pflege
    everyday  Alltag: Bank, Geldautomat, Post, Tanken, Laden, Toiletten …
    leisure   Freizeit: Büchereien, Treffs, Parks, Rastplätze, Boote
    stay      Übernachten: Hotels, Pensionen, Ferienwohnungen, Camping
    shop      weitere Geschäfte (Mode, Optiker, Fahrrad …), zu „Geschäfte“

`type` names the place's own sign in the app. Leaves out what is private,
the rides of the Wunderland park (tagged as playgrounds) and unnamed
information boards.

Charging points come from the register of the Bundesnetzagentur (NOW GmbH,
CC BY 4.0, in the Mobilithek), research/bnetza_ladesaeulen_kalkar.csv, when
it is there: it has all of them with their power; OSM's are left out then.

Overpass query: see docs/daten.md.
"""
import csv, json, math, os, re, sys
R, OUT = sys.argv[1], sys.argv[2]
raw = json.load(open(f'{R}/osm_alltag.json'))
geo = json.load(open(f'{R}/osm_parking.json'))['elements']
streets = json.load(open(f'{OUT}/streets.json'))['streets']

# OSM tag → (category, type, German, English). The first match wins.
RULES = [
    ('amenity', 'kindergarten', 'kids', 'kita', 'Kita', 'Kindergarten'),
    ('amenity', 'childcare', 'kids', 'kita', 'Kinderbetreuung', 'Child care'),
    ('amenity', 'school', 'kids', 'school', 'Schule', 'School'),
    ('leisure', 'playground', 'kids', 'playground', 'Spielplatz', 'Playground'),
    ('amenity', 'pharmacy', 'health', 'pharmacy', 'Apotheke', 'Pharmacy'),
    ('amenity', 'hospital', 'health', 'hospital', 'Krankenhaus', 'Hospital'),
    ('amenity', 'doctors', 'health', 'doctor', 'Arztpraxis', 'Doctor'),
    ('amenity', 'dentist', 'health', 'dentist', 'Zahnarzt', 'Dentist'),
    ('amenity', 'clinic', 'health', 'doctor', 'Praxis', 'Clinic'),
    ('amenity', 'veterinary', 'health', 'vet', 'Tierarzt', 'Vet'),
    ('amenity', 'social_facility', 'health', 'care', 'Pflege und Betreuung', 'Care'),
    ('amenity', 'bank', 'everyday', 'bank', 'Bank', 'Bank'),
    ('amenity', 'atm', 'everyday', 'atm', 'Geldautomat', 'Cash machine'),
    ('amenity', 'post_office', 'everyday', 'post', 'Post', 'Post office'),
    ('amenity', 'post_box', 'everyday', 'postbox', 'Briefkasten', 'Post box'),
    ('amenity', 'fuel', 'everyday', 'fuel', 'Tankstelle', 'Petrol station'),
    ('amenity', 'charging_station', 'everyday', 'charging', 'Ladesäule', 'Charging point'),
    ('amenity', 'car_wash', 'everyday', 'carwash', 'Waschanlage', 'Car wash'),
    ('amenity', 'toilets', 'everyday', 'toilets', 'Öffentliche Toilette', 'Public toilet'),
    ('amenity', 'townhall', 'everyday', 'townhall', 'Rathaus', 'Town hall'),
    ('amenity', 'police', 'everyday', 'police', 'Polizei', 'Police'),
    ('amenity', 'recycling', 'everyday', 'recycling', 'Wertstoffcontainer', 'Recycling'),
    ('amenity', 'library', 'leisure', 'library', 'Bücherei', 'Library'),
    ('amenity', 'community_centre', 'leisure', 'community', 'Treffpunkt', 'Community centre'),
    ('amenity', 'youth_centre', 'leisure', 'community', 'Jugendtreff', 'Youth centre'),
    ('amenity', 'bicycle_rental', 'leisure', 'bike', 'Fahrradverleih', 'Bike rental'),
    ('leisure', 'park', 'leisure', 'park', 'Park', 'Park'),
    ('leisure', 'marina', 'leisure', 'boat', 'Hafen', 'Marina'),
    ('leisure', 'slipway', 'leisure', 'boat', 'Bootsrampe', 'Slipway'),
    ('leisure', 'dog_park', 'leisure', 'pets', 'Hundewiese', 'Dog park'),
    ('tourism', 'picnic_site', 'leisure', 'picnic', 'Rastplatz', 'Picnic site'),
    ('tourism', 'viewpoint', 'leisure', 'view', 'Aussichtspunkt', 'Viewpoint'),
    ('tourism', 'information', 'leisure', 'info', 'Information', 'Information'),
    ('tourism', 'hotel', 'stay', 'hotel', 'Hotel', 'Hotel'),
    ('tourism', 'guest_house', 'stay', 'hotel', 'Pension', 'Guest house'),
    ('tourism', 'hostel', 'stay', 'hotel', 'Herberge', 'Hostel'),
    ('tourism', 'apartment', 'stay', 'apartment', 'Ferienwohnung', 'Holiday flat'),
    ('tourism', 'chalet', 'stay', 'apartment', 'Ferienhaus', 'Holiday home'),
    ('tourism', 'camp_site', 'stay', 'camping', 'Campingplatz', 'Campsite'),
    ('tourism', 'caravan_site', 'stay', 'camping', 'Wohnmobilplatz', 'Motorhome site'),
    ('shop', 'hairdresser', 'shop', 'hairdresser', 'Friseur', 'Hairdresser'),
    ('shop', 'beauty', 'shop', 'beauty', 'Kosmetik', 'Beauty'),
    ('shop', 'clothes', 'shop', 'clothes', 'Mode', 'Clothes'),
    ('shop', 'shoes', 'shop', 'clothes', 'Schuhe', 'Shoes'),
    ('shop', 'optician', 'shop', 'optician', 'Optiker', 'Optician'),
    ('shop', 'bicycle', 'shop', 'bike', 'Fahrradladen', 'Bike shop'),
    ('shop', 'doityourself', 'shop', 'hardware', 'Baumarkt', 'DIY store'),
    ('shop', 'hardware', 'shop', 'hardware', 'Eisenwaren', 'Hardware'),
    ('shop', 'pet', 'shop', 'pets', 'Tierbedarf', 'Pet shop'),
    ('shop', 'florist', 'shop', 'florist', 'Blumen', 'Florist'),
    ('shop', 'garden_centre', 'shop', 'florist', 'Gartencenter', 'Garden centre'),
    ('shop', 'furniture', 'shop', 'furniture', 'Möbel', 'Furniture'),
    ('shop', 'bed', 'shop', 'furniture', 'Betten', 'Beds'),
    ('shop', 'bathroom_furnishing', 'shop', 'furniture', 'Bad', 'Bathrooms'),
    ('shop', 'gift', 'shop', 'gift', 'Geschenke', 'Gifts'),
    ('shop', 'art', 'shop', 'gift', 'Kunst', 'Art'),
    ('shop', 'variety_store', 'shop', 'gift', 'Kaufhaus', 'Variety store'),
    ('shop', 'books', 'shop', 'books', 'Bücher', 'Books'),
    ('shop', 'car_repair', 'shop', 'car', 'Werkstatt', 'Car repair'),
    ('shop', 'car', 'shop', 'car', 'Autohaus', 'Car dealer'),
    ('shop', 'car_parts', 'shop', 'car', 'Autoteile', 'Car parts'),
    ('shop', 'motorcycle', 'shop', 'car', 'Motorräder', 'Motorbikes'),
    ('shop', 'tattoo', 'shop', 'beauty', 'Tattoo', 'Tattoo'),
    ('shop', 'mobile_phone', 'shop', 'phone', 'Handy', 'Mobile phones'),
    ('shop', 'electronics', 'shop', 'phone', 'Elektronik', 'Electronics'),
]
WUNDERLAND = (51.758, 6.318, 51.768, 6.336)  # the park: rides, picnic tables, its own hotel

LAT0 = 51.74
def xy(lat, lon): return (lon * 111320 * math.cos(math.radians(LAT0)), lat * 110540)
def seg_dist(p, a, b):
    (px, py), (ax, ay), (bx, by) = p, a, b
    dx, dy = bx - ax, by - ay
    t = 0 if dx == dy == 0 else max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)
PLACES = {'Kalkar': 'kalkar', 'Appeldorn': 'appeldorn', 'Bylerward': 'bylerward', 'Emmericher Eyland': 'emmericher-eyland',
          'Grieth': 'grieth', 'Hanselaer': 'hanselaer', 'Hönnepel': 'hoennepel', 'Kehrum': 'kehrum',
          'Neulouisendorf': 'neulouisendorf', 'Niedermörmter': 'niedermoermter', 'Wissel': 'wissel'}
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

BNETZA = f'{R}/bnetza_ladesaeulen_kalkar.csv'
register = list(csv.DictReader(open(BNETZA, encoding='utf-8'), delimiter=';')) if os.path.exists(BNETZA) else []

# Stations at one spot (four columns at a hotel) become one pin.
sites = {}
for r in register:
    if r['betriebsstatus'] != 'In Betrieb': continue
    lat, lon = float(r['breitengrad'].replace(',', '.')), float(r['laengengrad'].replace(',', '.'))
    # By address ("Römerstrasse 1" and "Römerstrasse Kalkar 1" are one).
    spot = re.sub(r'[^a-z0-9]', '', (r['strasse'] + r['hausnummer']).lower().replace('kalkar', '').replace('str.', 'strasse').replace('straße', 'strasse'))
    site = sites.setdefault(spot, {'lat': lat, 'lon': lon, 'rows': []})
    site['rows'].append(r)
out = []
for site in sites.values():
    rows = site['rows']
    kw = max(int(float(r['ladestation_nennleistung'].replace(',', '.'))) for r in rows)
    points = sum(int(r['anzahl_ladepunkte']) for r in rows)
    fast = any(r['ladestation_art'].startswith('Schnell') for r in rows)
    first = rows[0]
    street = ' '.join(f"{first['strasse']} {first['hausnummer']}".split())
    p = xy(site['lat'], site['lon'])
    de = 'Schnellladesäule' if fast else 'Ladesäule'
    en = 'Fast charger' if fast else 'Charging point'
    out.append({
        'name': first['betreiber_anzeigename'] or de,
        'category': 'everyday', 'type': 'charging',
        'description': f"{de} · bis {kw} kW · {points} {'Ladepunkt' if points == 1 else 'Ladepunkte'} (Bundesnetzagentur)",
        'description_en': f"{en} · up to {kw} kW · {points} {'point' if points == 1 else 'points'} (Bundesnetzagentur)",
        'address': f'{street}, 47546 Kalkar', 'ortsteil': ortsteil(p, nearest_road(p)),
        'lat': round(site['lat'], 5), 'lon': round(site['lon'], 5),
        'bnetza': ','.join(r['ladestation_id'] for r in rows),
    })
for e in raw['elements']:
    t = e['tags']
    rule = next((r for r in RULES if t.get(r[0]) == r[1]), None)
    if rule is None or t.get('access') in ('private', 'no', 'customers', 'military'): continue
    _, _, category, kind, de, en = rule
    if kind == 'charging' and register: continue
    c = e.get('center') or {'lat': e['lat'], 'lon': e['lon']}
    lat, lon = c['lat'], c['lon']
    name = t.get('name')
    in_park = WUNDERLAND[0] < lat < WUNDERLAND[2] and WUNDERLAND[1] < lon < WUNDERLAND[3]
    # Inside the park only with a ticket; its hotel houses become one entry below.
    if in_park and kind in ('playground', 'picnic', 'toilets'): continue
    if kind == 'info' and (not name or t.get('information') not in ('office', 'visitor_centre')): continue
    if kind == 'social' and not name: continue
    p = xy(lat, lon)
    road = nearest_road(p)
    street = t.get('addr:street')
    address = (f"{street} {t.get('addr:housenumber', '')}".strip() if street else road) + ', 47546 Kalkar'
    website = t.get('website') or t.get('contact:website')
    out.append({k: v for k, v in {
        'name': name or de, 'category': category, 'type': kind,
        'description': de, 'description_en': en,
        'address': address, 'ortsteil': ortsteil(p, street or road),
        'hoursText': t.get('opening_hours'),
        'website': website if (website or '').startswith('https://') else None,
        'lat': round(lat, 5), 'lon': round(lon, 5), 'osm': f"{e['type']}/{e['id']}",
    }.items() if v is not None})

# The park's hotel: one entry for its houses, at the main building.
houses = [o for o in out if o['type'] == 'hotel' and WUNDERLAND[0] < o['lat'] < WUNDERLAND[2] and WUNDERLAND[1] < o['lon'] < WUNDERLAND[3]]
if houses:
    main = next((o for o in houses if o['name'] == 'Wunderland Kalkar'), houses[0])
    others = sorted(o['name'] for o in houses if o is not main)
    main['name'] = 'Wunderland Kalkar Hotel'
    if others:
        main['description'] = 'Hotel, Häuser ' + ', '.join(others)
        main['description_en'] = 'Hotel, houses ' + ', '.join(others)
    out = [o for o in out if o is main or o not in houses]

# Unnamed places of one type close together (several tables of one picnic
# site, two boxes at one corner) become one pin.
kept = []
for o in out:
    if o['name'] == o['description'] and any(
        k['type'] == o['type'] and k['name'] == k['description'] and math.dist(xy(o['lat'], o['lon']), xy(k['lat'], k['lon'])) < 100
        for k in kept):
        continue
    kept.append(o)
out = kept

out.sort(key=lambda s: (s['category'], s['type'], s['name']))
with open(f'{OUT}/alltag.json', 'w', encoding='utf-8') as f:
    json.dump({'comment': 'Orte für den Alltag in Kalkar aus OpenStreetMap, nach Kartenfilter (category) und Zeichen (type). Öffnungszeiten (hoursText) wie in OSM, ungeprüft.',
               'source': 'https://www.openstreetmap.org/', 'license': 'ODbL 1.0, © OpenStreetMap-Mitwirkende',
               'retrievedAt': raw['osm3s']['timestamp_osm_base'][:10], 'places': out}, f, ensure_ascii=False, indent=1)
import collections
print(collections.Counter((s['category'], s['type']) for s in out))
print(len(out))

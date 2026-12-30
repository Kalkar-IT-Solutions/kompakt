"""Builds the places around Kalkar for planning a day out.

    python3 -I tool/seed/build_umgebung.py tool/seed/research assets/seed

The app is for Kalkar: Kalkar itself comes from the other seeds; this adds
only what lies around it, within 9 km of the market square (Moyland,
Louisendorf, Marienbaum, Uedem, Rees …), and the Xantener Südsee (Wardt,
Lüttingen) as the one place further out people go from Kalkar. Sights and
museums count for the whole map area: they show what the region has for a
day out. Farm shops further out are in hoflaeden.json (regional on
purpose). Map filters:

    food     restaurants, cafés, snack bars, pubs, ice cream (named)
    leisure  parks, nature reserves, beaches, lakes to swim, marinas,
             viewpoints, zoos, theme parks, attractions, theatres …
    sport    sports grounds, golf, minigolf, pools, riding, climbing …
    stay     hotels, guest houses, hostels, campsites, holiday homes
    sight    castles, mills, gates, ruins, monuments (named)
    museum   museums and galleries

Sources: research/osm_umgebung.json (Overpass, bbox query in docs/daten.md;
© OpenStreetMap contributors, ODbL) and, for the part in the Kreis Wesel
(Xanten, Sonsbeck …), research/rvr_poi_umgebung.csv from the Regionalverband
Ruhr ("POI", Mobilithek, dl-de/by-2-0), added where OSM has no place of that
name within 300 m. Leaves out what is in Kalkar (its OSM ids are in the
other research files), private, unnamed where a name is needed, info boards
and playgrounds. `town` is the nearest town or village
(research/osm_orte_umgebung.json).
"""
import csv, json, math, re, sys
R, OUT = sys.argv[1], sys.argv[2]
BBOX = (51.62, 6.10, 51.86, 6.52)
osm = json.load(open(f'{R}/osm_umgebung.json'))
places = [(e['tags']['name'], e['lat'], e['lon'], e['tags']['place']) for e in json.load(open(f'{R}/osm_orte_umgebung.json'))['elements']]
in_kalkar = set()
for f in ('osm_gastro.json', 'osm_alltag.json', 'osm_sport.json'):
    in_kalkar |= {f"{e['type']}/{e['id']}" for e in json.load(open(f'{R}/{f}'))['elements']}

MARKET = (51.7393, 6.2925)
NEAR_M = 9000
def in_suedsee(lat, lon):
    """Lake, beach and Wardt; at its south end only the harbour east of the
    Archaeological Park (which is kept by hand) and not the old town."""
    if not (6.425 <= lon <= 6.470 and lat <= 51.692): return False
    return lat >= 51.675 or (lat >= 51.669 and lon >= 6.452)
def is_near(lat, lon):
    return dist_m((lat, lon), MARKET) <= NEAR_M or in_suedsee(lat, lon)

def dist_m(a, b):
    return math.hypot((a[0] - b[0]) * 111000, (a[1] - b[1]) * 111000 * math.cos(math.radians(51.7)))
def town(lat, lon):
    """The nearest town or village; a hamlet only when nothing bigger is near."""
    weight = {'city': 0.6, 'town': 0.7, 'village': 1.0, 'suburb': 1.0, 'hamlet': 1.6}
    return min(places, key=lambda p: dist_m((lat, lon), (p[1], p[2])) * weight[p[3]])[0]

# (key, value) → (category, type, German, English); first match wins.
RULES = [
    ('amenity', 'restaurant', 'food', 'restaurant', 'Restaurant', 'Restaurant'),
    ('amenity', 'cafe', 'food', 'cafe', 'Café', 'Café'),
    ('amenity', 'fast_food', 'food', 'imbiss', 'Imbiss', 'Snack bar'),
    ('amenity', 'pub', 'food', 'kneipe', 'Kneipe', 'Pub'),
    ('amenity', 'bar', 'food', 'kneipe', 'Bar', 'Bar'),
    ('amenity', 'biergarten', 'food', 'kneipe', 'Biergarten', 'Beer garden'),
    ('amenity', 'ice_cream', 'food', 'eiscafe', 'Eiscafé', 'Ice cream'),
    ('tourism', 'hotel', 'stay', 'hotel', 'Hotel', 'Hotel'),
    ('tourism', 'guest_house', 'stay', 'hotel', 'Pension', 'Guest house'),
    ('tourism', 'hostel', 'stay', 'hotel', 'Herberge', 'Hostel'),
    ('tourism', 'camp_site', 'stay', 'camping', 'Campingplatz', 'Campsite'),
    ('tourism', 'caravan_site', 'stay', 'camping', 'Wohnmobilplatz', 'Motorhome site'),
    ('tourism', 'apartment', 'stay', 'apartment', 'Ferienwohnung', 'Holiday flat'),
    ('tourism', 'chalet', 'stay', 'apartment', 'Ferienhaus', 'Holiday home'),
    ('tourism', 'museum', 'museum', 'museum', 'Museum', 'Museum'),
    ('tourism', 'gallery', 'museum', 'museum', 'Galerie', 'Gallery'),
    ('tourism', 'zoo', 'leisure', 'zoo', 'Tierpark', 'Zoo'),
    ('tourism', 'theme_park', 'leisure', 'park', 'Freizeitpark', 'Theme park'),
    ('tourism', 'attraction', 'leisure', 'view', 'Ausflugsziel', 'Attraction'),
    ('tourism', 'viewpoint', 'leisure', 'view', 'Aussichtspunkt', 'Viewpoint'),
    ('tourism', 'picnic_site', 'leisure', 'picnic', 'Rastplatz', 'Picnic site'),
    ('leisure', 'park', 'leisure', 'park', 'Park', 'Park'),
    ('leisure', 'nature_reserve', 'leisure', 'nature', 'Naturschutzgebiet', 'Nature reserve'),
    ('natural', 'beach', 'leisure', 'boat', 'Strand', 'Beach'),
    ('leisure', 'beach_resort', 'leisure', 'boat', 'Strandbad', 'Lido'),
    ('leisure', 'swimming_area', 'leisure', 'boat', 'Badestelle', 'Bathing spot'),
    ('leisure', 'marina', 'leisure', 'boat', 'Hafen', 'Marina'),
    ('leisure', 'bird_hide', 'leisure', 'nature', 'Vogelbeobachtung', 'Bird hide'),
    ('leisure', 'dog_park', 'leisure', 'pets', 'Hundewiese', 'Dog park'),
    ('amenity', 'theatre', 'leisure', 'theatre', 'Theater', 'Theatre'),
    ('amenity', 'cinema', 'leisure', 'theatre', 'Kino', 'Cinema'),
    ('amenity', 'arts_centre', 'leisure', 'theatre', 'Kulturzentrum', 'Arts centre'),
    ('amenity', 'boat_rental', 'leisure', 'boat', 'Bootsverleih', 'Boat rental'),
    ('amenity', 'bicycle_rental', 'leisure', 'bike', 'Fahrradverleih', 'Bike rental'),
    ('leisure', 'golf_course', 'sport', 'golf', 'Golf', 'Golf'),
    ('leisure', 'miniature_golf', 'sport', 'golf', 'Minigolf', 'Minigolf'),
    ('leisure', 'water_park', 'sport', 'swim', 'Schwimmbad', 'Pool'),
    ('leisure', 'swimming_pool', 'sport', 'swim', 'Schwimmbad', 'Pool'),
    ('leisure', 'horse_riding', 'sport', 'riding', 'Reiten', 'Riding'),
    ('leisure', 'climbing', 'sport', 'sport', 'Klettern', 'Climbing'),
    ('leisure', 'ice_rink', 'sport', 'sport', 'Eisbahn', 'Ice rink'),
    ('leisure', 'bowling_alley', 'sport', 'sport', 'Bowling', 'Bowling'),
    ('leisure', 'trampoline_park', 'sport', 'sport', 'Trampolinhalle', 'Trampoline park'),
    ('leisure', 'escape_game', 'sport', 'sport', 'Escape Room', 'Escape room'),
    ('leisure', 'fitness_centre', 'sport', 'sport', 'Fitness', 'Gym'),
    ('leisure', 'stadium', 'sport', 'sport', 'Stadion', 'Stadium'),
    ('leisure', 'sports_centre', 'sport', 'sport', 'Sportanlage', 'Sports ground'),
    ('historic', 'castle', 'sight', 'castle', 'Burg oder Schloss', 'Castle'),
    ('historic', 'manor', 'sight', 'castle', 'Herrenhaus', 'Manor'),
    ('historic', 'ruins', 'sight', 'castle', 'Ruine', 'Ruins'),
    ('historic', 'city_gate', 'sight', 'castle', 'Stadttor', 'City gate'),
    ('historic', 'windmill', 'sight', 'mill', 'Windmühle', 'Windmill'),
    ('historic', 'watermill', 'sight', 'mill', 'Wassermühle', 'Watermill'),
    ('historic', 'monument', 'sight', 'monument', 'Denkmal', 'Monument'),
    ('historic', 'archaeological_site', 'sight', 'monument', 'Bodendenkmal', 'Archaeological site'),
]
# Kinds that may stay unnamed (a beach, a marina, a pool open to all).
NAMELESS_OK = {'boat', 'view'}
CUISINE = {'italian': 'italienisch', 'pizza': 'Pizza', 'greek': 'griechisch', 'german': 'deutsch', 'regional': 'regional',
           'chinese': 'chinesisch', 'asian': 'asiatisch', 'turkish': 'türkisch', 'kebab': 'Döner', 'burger': 'Burger',
           'ice_cream': 'Eis', 'cake': 'Kuchen', 'coffee_shop': 'Kaffee', 'steak_house': 'Steak', 'fish': 'Fisch',
           'indian': 'indisch', 'vietnamese': 'vietnamesisch', 'thai': 'thailändisch', 'spanish': 'spanisch',
           'mexican': 'mexikanisch', 'balkan': 'Balkan', 'sushi': 'Sushi', 'japanese': 'japanisch', 'dutch': 'niederländisch'}

KALKAR = {'Kalkar', 'Altkalkar', 'Appeldorn', 'Bylerward', 'Emmericher Eyland', 'Grieth', 'Hanselaer', 'Hönnepel',
          'Kehrum', 'Neulouisendorf', 'Niedermörmter', 'Wissel', 'Wisselward', 'Oybaum', 'Mühlenfeld', 'Till'}
SPORTS = {'soccer': 'Fußball', 'tennis': 'Tennis', 'swimming': 'Schwimmen', 'equestrian': 'Reiten', 'golf': 'Golf',
          'shooting': 'Schießsport', 'multi': '', 'fitness': 'Fitness', 'gymnastics': 'Turnen', 'athletics': 'Leichtathletik',
          'handball': 'Handball', 'basketball': 'Basketball', 'volleyball': 'Volleyball', 'beachvolleyball': 'Beachvolleyball',
          'climbing': 'Klettern', 'bowling': 'Bowling', '10pin': 'Bowling', 'table_tennis': 'Tischtennis', 'skateboard': 'Skaten',
          'canoe': 'Kanu', 'sailing': 'Segeln', 'rowing': 'Rudern', 'karting': 'Kart', 'motocross': 'Motocross',
          'model_aerodrome': 'Modellflug', 'badminton': 'Badminton', 'squash': 'Squash', 'martial_arts': 'Kampfsport'}

out = []
for e in osm['elements']:
    ref = f"{e['type']}/{e['id']}"
    t = e['tags']
    rule = next((r for r in RULES if t.get(r[0]) == r[1]), None)
    if rule is None or ref in in_kalkar: continue
    if t.get('addr:city') == 'Kalkar': continue
    if t.get('access') in ('private', 'no', 'customers', 'members', 'military'): continue
    _, _, category, kind, de, en = rule
    name = t.get('name')
    if not name and kind not in NAMELESS_OK: continue
    if kind == 'swim' and t.get('access') not in (None, 'yes', 'permissive'): continue
    if kind == 'swim' and not name: continue
    c = e.get('center') or {'lat': e['lat'], 'lon': e['lon']}
    lat, lon = c['lat'], c['lon']
    in_bbox = BBOX[0] <= lat <= BBOX[2] and BBOX[1] <= lon <= BBOX[3]
    if not (is_near(lat, lon) or (category in ('sight', 'museum') and in_bbox)): continue
    where = town(lat, lon)
    if where in KALKAR: continue
    # The same place twice in OSM (a node and its building; a golf course in
    # parts); big areas further apart than a café's branches.
    near = 1500 if kind in ('golf', 'park', 'nature') else 600
    if name and any(o.get('name') == name and dist_m((lat, lon), (o['lat'], o['lon'])) < near for o in out): continue
    cuisine = ', '.join(dict.fromkeys(CUISINE[c] for c in t.get('cuisine', '').split(';') if c in CUISINE))
    sport = SPORTS.get(t.get('sport', '').split(';')[0], '')
    description = de + (f' · {cuisine}' if cuisine else '') + (f' · {sport}' if category == 'sport' and sport else '')
    street = t.get('addr:street')
    address = f"{street} {t.get('addr:housenumber', '')}".strip() + f", {t.get('addr:city') or where}" if street else where
    website = t.get('website') or t.get('contact:website')
    out.append({k: v for k, v in {
        'name': name or f'{de} {where}', 'category': category, 'type': kind,
        'description': description, 'description_en': en,
        'town': where, 'address': address, 'hoursText': t.get('opening_hours'),
        'website': website if (website or '').startswith('https://') else None,
        'lat': round(lat, 5), 'lon': round(lon, 5), 'osm': ref,
    }.items() if v is not None})

# Regionalverband Ruhr: UTM 32N → WGS84 (EPSG:25832, GRS80 ≈ WGS84 here).
def utm_to_wgs84(e, n, zone=32):
    a, f, k0 = 6378137.0, 1 / 298.257222101, 0.9996
    e2 = f * (2 - f); ep2 = e2 / (1 - e2)
    x, y = e - 500000.0, n
    m = y / k0
    mu = m / (a * (1 - e2 / 4 - 3 * e2 ** 2 / 64 - 5 * e2 ** 3 / 256))
    e1 = (1 - math.sqrt(1 - e2)) / (1 + math.sqrt(1 - e2))
    p1 = mu + (3 * e1 / 2 - 27 * e1 ** 3 / 32) * math.sin(2 * mu) + (21 * e1 ** 2 / 16 - 55 * e1 ** 4 / 32) * math.sin(4 * mu) \
        + (151 * e1 ** 3 / 96) * math.sin(6 * mu) + (1097 * e1 ** 4 / 512) * math.sin(8 * mu)
    n1 = a / math.sqrt(1 - e2 * math.sin(p1) ** 2)
    t1 = math.tan(p1) ** 2; c1 = ep2 * math.cos(p1) ** 2
    r1 = a * (1 - e2) / (1 - e2 * math.sin(p1) ** 2) ** 1.5
    d = x / (n1 * k0)
    lat = p1 - (n1 * math.tan(p1) / r1) * (d ** 2 / 2 - (5 + 3 * t1 + 10 * c1 - 4 * c1 ** 2 - 9 * ep2) * d ** 4 / 24
                                           + (61 + 90 * t1 + 298 * c1 + 45 * t1 ** 2 - 252 * ep2 - 3 * c1 ** 2) * d ** 6 / 720)
    lon = (d - (1 + 2 * t1 + c1) * d ** 3 / 6 + (5 - 2 * c1 + 28 * t1 - 3 * c1 ** 2 + 8 * ep2 + 24 * t1 ** 2) * d ** 5 / 120) / math.cos(p1)
    return math.degrees(lat), (zone - 1) * 6 - 180 + 3 + math.degrees(lon)

RVR_RULES = [  # (substring of kategorie_pfad, category, type, German, English)
    ('Gastronomie/Restaurants', 'food', 'restaurant', 'Restaurant', 'Restaurant'),
    ('Gastronomie/Cafes', 'food', 'cafe', 'Café', 'Café'),
    ('Gastronomie/Bauernhofcafes', 'food', 'cafe', 'Hofcafé', 'Farm café'),
    ('Gastronomie/Eisdielen', 'food', 'eiscafe', 'Eiscafé', 'Ice cream'),
    ('Gastronomie/Biergärten', 'food', 'kneipe', 'Biergarten', 'Beer garden'),
    ('Gastronomie/Imbisse', 'food', 'imbiss', 'Imbiss', 'Snack bar'),
    ('Gastronomie/Kneipen', 'food', 'kneipe', 'Kneipe', 'Pub'),
    ('/Museen/', 'museum', 'museum', 'Museum', 'Museum'),
    ('Freizeit allgemein', 'leisure', 'view', 'Ausflugsziel', 'Attraction'),
    ('Minigolf', 'sport', 'golf', 'Minigolf', 'Minigolf'),
    ('Golf', 'sport', 'golf', 'Golf', 'Golf'),
    ('Schwimm', 'sport', 'swim', 'Schwimmbad', 'Pool'),
    ('Klettern', 'sport', 'sport', 'Klettern', 'Climbing'),
    ('Reit', 'sport', 'riding', 'Reiten', 'Riding'),
    ('Theater und Musik', 'leisure', 'theatre', 'Bühne', 'Stage'),
    ('Windmühlen', 'sight', 'mill', 'Windmühle', 'Windmill'),
    ('Unterkünfte/Hotels', 'stay', 'hotel', 'Hotel', 'Hotel'),
    ('Campingplätze', 'stay', 'camping', 'Campingplatz', 'Campsite'),
]
GENERIC = r'\b(restaurant|ristorante|cafe|café|hotel|gasthaus|gaststätte|pizzeria|imbiss|bistro|eiscafe|eiscafé|landgasthof|museum)\b'
def norm(s): return re.sub(r'[^a-z0-9äöüß]', '', re.sub(GENERIC, '', s.lower()))
rvr = 0
for r in csv.DictReader(open(f'{R}/rvr_poi_umgebung.csv', encoding='utf-8'), delimiter=';'):
    rule = next((x for x in RVR_RULES if x[0] in r['kategorie_pfad']), None)
    if rule is None or not r['name'] or not r['rechts_utm']: continue
    lat, lon = utm_to_wgs84(float(r['rechts_utm']), float(r['hoch_utm']))
    in_bbox = BBOX[0] <= lat <= BBOX[2] and BBOX[1] <= lon <= BBOX[3]
    if not (is_near(lat, lon) or (rule[1] in ('sight', 'museum') and in_bbox)): continue
    key = norm(r['name'])
    if len(key) >= 4 and any((norm(o['name'])[:10] == key[:10] or key in norm(o['name']) or norm(o['name']) in key)
           and dist_m((lat, lon), (o['lat'], o['lon'])) < 800 for o in out): continue
    if town(lat, lon) in KALKAR: continue
    _, category, kind, de, en = rule
    street = f"{r['strasse']} {r['hausnummer']}".strip()
    link = r['link'] if r['link'].startswith('https://') else None
    out.append({k: v for k, v in {
        'name': r['name'], 'category': category, 'type': kind,
        'description': f'{de} (Regionalverband Ruhr)', 'description_en': f'{en} (Regionalverband Ruhr)',
        'town': r['ort'], 'address': f"{street}, {r['plz']} {r['ort']}".strip(', ') if street else r['ort'],
        'website': link, 'lat': round(lat, 5), 'lon': round(lon, 5), 'rvr': r['poi_id'],
    }.items() if v is not None})
    rvr += 1

# Leave out what the hand-kept sights already show (Schloss Moyland twice
# on one spot): same name core within 500 m, or any sight or museum
# within 60 m of a hand-kept one.
kept_by_hand = [(p['name'], p['lat'], p['lon']) for p in json.load(open(f'{OUT}/umgebung.json'))['places']
                if 'lat' in p and 'lon' in p]
def by_hand(o):
    key = norm(o['name'])
    for name, lat, lon in kept_by_hand:
        d = dist_m((o['lat'], o['lon']), (lat, lon))
        other = norm(name)
        if d < 500 and len(key) >= 4 and (key in other or other in key or key[:10] == other[:10]):
            return True
        if d < 60 and o['category'] in ('sight', 'museum', 'leisure'):
            return True
    return False
dropped = [o['name'] for o in out if by_hand(o)]
out = [o for o in out if not by_hand(o)]
print('already kept by hand:', len(dropped), dropped[:12])

out.sort(key=lambda s: (s['category'], s['town'], s['name']))
with open(f'{OUT}/umgebung_orte.json', 'w', encoding='utf-8') as f:
    json.dump({'comment': 'Lokale, Freizeit, Sport, Übernachten und Ausflugsziele rund um Kalkar: bis 9 km vom Markt und die Xantener Südsee. OpenStreetMap (ODbL) und für den Kreis Wesel der Regionalverband Ruhr (dl-de/by-2-0); Zeiten wie in OSM, ungeprüft.',
               'sources': ['https://www.openstreetmap.org/', 'https://www.mobilithek.info/ (Regionalverband Ruhr, POI)'],
               'license': 'ODbL 1.0, © OpenStreetMap-Mitwirkende; dl-de/by-2-0, Regionalverband Ruhr',
               'retrievedAt': osm['osm3s']['timestamp_osm_base'][:10], 'places': out}, f, ensure_ascii=False, indent=1)
import collections
print(collections.Counter(o['category'] for o in out), 'RVR:', rvr)
print(collections.Counter(o['town'] for o in out).most_common(12))
print(len(out))

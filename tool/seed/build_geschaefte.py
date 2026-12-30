"""Builds the town shop seed of Kalkar Kompakt.

    python3 -I tool/seed/build_geschaefte.py tool/seed/research assets/seed

Reads research/osm_geschaefte.json (Overpass, `out tags center`: shop=
supermarket, convenience, bakery, butcher, chemist, beverages … inside
Kalkar; © OpenStreetMap contributors, ODbL) and research/geschaefte.json
(per OSM id what the shops' own pages say: hours, address, Ortsteil, or
`skip` with a reason), writes assets/seed/geschaefte.json. The research
wins over OSM; OSM hours are kept only when the research confirms them.

Overpass query:

    area["name"="Kalkar"]["boundary"="administrative"]["admin_level"="8"]->.a;
    nwr["shop"~"^(supermarket|convenience|bakery|butcher|chemist|beverages|greengrocer|kiosk|organic|deli|pastry)$"](area.a);
    out tags center;
"""
import json, sys
R, OUT = sys.argv[1], sys.argv[2]
osm = json.load(open(f'{R}/osm_geschaefte.json'))
research = json.load(open(f'{R}/geschaefte.json'))
KIND = {'supermarket': 'supermarkt', 'bakery': 'baeckerei', 'pastry': 'baeckerei', 'butcher': 'metzgerei',
        'chemist': 'drogerie', 'beverages': 'getraenkemarkt', 'convenience': 'dorfladen'}

shops = []
for e in osm['elements']:
    ref = f"{e['type']}/{e['id']}"
    r = research['shops'].get(ref)
    if r is None or r.get('skip'):
        continue
    t = e['tags']
    c = e.get('center') or {'lat': e['lat'], 'lon': e['lon']}
    website = r.get('website') or t.get('website') or t.get('contact:website')
    if website and website.startswith('http://'):
        website = None
    shop = {
        'name': r.get('name') or t['name'],
        'kind': r.get('kind') or KIND[t['shop']],
        'ortsteil': r['ortsteil'],
        'address': r.get('address'),
        'lat': round(c['lat'], 5), 'lon': round(c['lon'], 5),
        'hoursText': r.get('hoursText'),
        'hours': r.get('hours'),
        'website': website,
        'instagram': r.get('instagram'),
        'facebook': r.get('facebook'),
        'phone': r.get('phone') or t.get('phone') or t.get('contact:phone'),
        'osm': ref,
        'sources': r.get('sources', []) + [f'https://www.openstreetmap.org/{ref}'],
    }
    shops.append({k: v for k, v in shop.items() if v not in (None, [], '')})

missing = [k for k in research['shops'] if not k.startswith('#') and k not in {f"{e['type']}/{e['id']}" for e in osm['elements']}]
if missing:
    sys.exit(f'research names OSM objects the query did not return: {missing}')
shops.sort(key=lambda s: s['name'].lower())
with open(f'{OUT}/geschaefte.json', 'w', encoding='utf-8') as f:
    json.dump({
        'comment': 'Supermärkte, Bäckereien, Metzgereien, Drogerie und Getränkemarkt in Kalkar. Lage aus OpenStreetMap (© OpenStreetMap-Mitwirkende, ODbL), Zeiten und Adressen von den Seiten der Geschäfte (research/geschaefte.json).',
        'retrievedAt': research['retrievedAt'],
        'license': 'Lage aus OpenStreetMap, ODbL; Namensnennung in der App.',
        'shops': shops,
    }, f, ensure_ascii=False, indent=1)
for s in shops:
    print(s['kind'], '|', s['name'], '|', s['ortsteil'], '|', s.get('hoursText', '–'), '|', s.get('website', '–'))
print(len(shops))

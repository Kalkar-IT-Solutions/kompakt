"""Builds the Ortsteil seeds of Kalkar Kompakt from the research.

    python3 -I tool/seed/build_ortsteile.py tool/seed/research assets/seed

Reads research/ortsteile.json (research of 2026-10-26, a source per entry)
and the district's street table (open data, dl-de/zero-2-0), writes
assets/seed/ortsteile.json and assets/seed/streets.json, and tags and
extends assets/seed/events.json. Run it on a fresh events.json from
research/events.json: it adds, it does not remove.
"""
import csv, json, re, sys, collections
R, OUT = sys.argv[1], sys.argv[2]
d = json.load(open(f'{R}/ortsteile.json'))
OTS = ['Kalkar','Altkalkar','Appeldorn','Bylerward','Emmericher Eyland','Grieth','Hanselaer','Hönnepel','Kehrum','Neulouisendorf','Niedermörmter','Wissel','Wisselward']
def slug(n): return n.lower().replace('ö','oe').replace('ü','ue').replace('ä','ae').replace(' ','-')
IDS = {n: slug(n) for n in OTS}

# streets -> ortsteile (Kalkar only)
streets = collections.defaultdict(set)
rows = collections.defaultdict(list)
def num(x):
    try: return int(x)
    except ValueError: return None
for r in csv.DictReader(open(f'{R}/strassenschluessel.csv', encoding='utf-8'), delimiter=';'):
    if r['GEMEINDE'] == 'Kalkar' and r['ORTSTEIL'] in IDS:
        name = r['STRASSENNAME'].strip()
        streets[name].add(IDS[r['ORTSTEIL']])
        rows[name].append((IDS[r['ORTSTEIL']], num(r['HNRGERV']), num(r['HNRGERB']), num(r['HNRUNGV']), num(r['HNRUNGB'])))
def ot_at(street, number):
    """The Ortsteil of a house number, from the even/odd ranges of the table."""
    for ot, ev, eb, ov, ob in rows.get(street, []):
        lo, hi = (ev, eb) if number % 2 == 0 else (ov, ob)
        if lo is not None and hi is not None and lo <= number <= hi:
            return ot
    return None
json.dump({'comment': 'Straßen der Stadt Kalkar und ihre Ortsteile, aus der Straßenschlüsseltabelle des Kreises Kleve (Open Data, dl-de/zero-2-0). Eine Straße kann in mehreren Ortsteilen liegen.',
           'source': 'http://offenedaten.kreis-kleve.de/files/Fachbereich_6/gisverb/Strassenschluesseltabelle_Kreis_Kleve/Strassenschluessel_Kreis_Kleve.csv',
           'license': 'dl-de/zero-2-0', 'retrievedAt': '2026-10-26',
           'streets': {k: sorted(v) for k, v in sorted(streets.items())}},
          open(f'{OUT}/streets.json', 'w'), ensure_ascii=False, indent=1)

def ots_in(text):
    """Official Ortsteile named in a free text; 'Kalkar' only when nothing else matches."""
    if not text: return []
    found = [IDS[n] for n in OTS if n != 'Kalkar' and re.search(r'(?<![A-Za-zäöüß])' + re.escape(n) + r'(?![A-Za-zäöüß])', text)]
    return found

# Places whose Ortsteil is known from the research (kalkar.de pages).
KNOWN = {'St. Nicolai': 'kalkar', 'Bücherei Kalkar': 'kalkar', 'Kalkarer Mühle': 'kalkar',
         'Ratskeller Kalkar': 'kalkar', 'Marktstübchen Kalkar': 'kalkar', 'Wunderland Kalkar': 'hoennepel'}
def ot_of_place(place):
    if not place: return None
    hit = ots_in(place)
    if len(hit) == 1: return hit[0]
    if hit: return None
    for k, ot in KNOWN.items():
        if k in place: return ot
    for s in sorted(streets, key=len, reverse=True):
        base = s.replace('straße', 'str').replace('Straße', 'Str')
        m = re.search(re.escape(s) + r'\s+(\d+)', place) or (len(base) > 6 and re.search(re.escape(base) + r'\.?\s+(\d+)', place))
        if m:
            return ot_at(s, int(m.group(1))) or (next(iter(streets[s])) if len(streets[s]) == 1 else None)
        if (s in place or (len(base) > 6 and base in place)) and len(streets[s]) == 1:
            return next(iter(streets[s]))
    return None

def ot_of_label(label):
    if not label: return []
    if 'Moyland' in label or 'Bedburg-Hau' in label: return ['umgebung']
    hit = ots_in(label)
    if hit: return hit
    if label.strip() == 'Kalkar': return ['kalkar']
    return []

# --- events: tag existing seed events, add new ones
seed = json.load(open(f'{OUT}/events.json'))
by_url = {e.get('url'): e for e in d['events'] if e.get('url')}
def clean_place(e):
    if (e.get('place') or '').lower().startswith('unbekannt'): e.pop('place', None)
for e in seed['events']:
    r = by_url.get(e.get('url'))
    ots = ot_of_label(r['ortsteil']) if r else []
    if not ots:
        ot = ot_of_place(e.get('place', ''))
        ots = [ot] if ot else []
    if ots: e['ortsteile'] = ots
    clean_place(e)
def words(t): return {w for w in re.findall(r'[A-Za-zÄÖÜäöüß]{7,}', t.lower())}
by_day = collections.defaultdict(list)
for e in seed['events']: by_day[e['start'][:10]].append(e)
known = {(e['title'].strip().lower(), e['start'][:10]) for e in seed['events']}
known_urls = {e.get('url') for e in seed['events']}
added = 0
for r in d['events']:
    if r.get('url') in known_urls: continue
    if (r['title'].strip().lower(), r['start'][:10]) in known: continue
    # Same day and a shared longer word (Adventskonzert, Weihnachtslieder):
    # the same event from another page.
    if any(words(r['title']) & words(x['title']) for x in by_day[r['start'][:10]]): continue
    ots = ot_of_label(r.get('ortsteil'))
    if not ots:
        ot = ot_of_place(r.get('place', ''))
        ots = [ot] if ot else []
    e = {k: r[k] for k in ('title','kind','start','end','allDay','place','url') if r.get(k) not in (None, '')}
    e['kind'] = 'event'
    if ots: e['ortsteile'] = ots
    clean_place(e)
    e['source'] = r['source']
    seed['events'].append(e); added += 1
seed['comment'] = seed['comment'] + ' Ergänzt um Termine aus den Ortsteilen (Vereins- und Dorfseiten, katholisch-kalkar.de, moyland.de), Stand 26.10.2026. "ortsteil" aus der Recherche oder über die Straßenschlüsseltabelle des Kreises; "umgebung" = außerhalb Kalkars (Schloss Moyland, Bedburg-Hau).'
seed['events'].sort(key=lambda e: e['start'])
json.dump(seed, open(f'{OUT}/events.json','w'), ensure_ascii=False, indent=1)

# --- vereine
vereine = []
for v in d['vereine']:
    ots = ot_of_label(v.get('ortsteil'))
    if 'außerhalb' in (v.get('ortsteil') or ''): continue
    ots = [o for o in ots if o != 'umgebung']
    vereine.append({k: x for k, x in {
        'name': v['name'], 'category': v.get('category'), 'ortsteile': ots,
        'website': v.get('website'), 'email': v.get('contactEmail'),
        'page': v['source']}.items() if x not in (None, [], '')})
vereine.sort(key=lambda v: v['name'].lower())

# --- churches and parishes
parishes = []
for p in d['gottesdienste']['parishes']:
    parishes.append({k: x for k, x in {
        'name': p['name'], 'website': p.get('website'), 'office': p.get('office'),
        'churches': [{k2: x2 for k2, x2 in {'name': c['name'], 'ortsteil': (ot_of_label(c.get('ortsteil')) or [None])[0] if 'nicht geprüft' not in (c.get('ortsteil') or '') else None, 'address': c.get('address')}.items() if x2} for c in p.get('churches', [])],
        'source': p['source']}.items() if x not in (None, [], '')})
services = {'catholic': 'https://www.katholisch-kalkar.de/neuigkeiten-termine/gottesdienstzeiten',
            'protestant': 'https://www.ev-kirche-kalkar.de/'}

# --- markets with a rule or a date
markets = []
for m in d['maerkte']:
    ots = ot_of_label(m.get('ortsteil'))
    if not ots or ots == ['umgebung'] or 'nicht aktuell' in m['name'] or 'Mini-Supermarkt' in m['name']: continue
    markets.append({k: x for k, x in {
        'name': m['name'], 'ortsteil': ots[0], 'when': m.get('recurrence') or m.get('date'),
        'time': m.get('time'), 'place': m.get('place'), 'note': m.get('note'), 'source': m['source']}.items() if x})

places = {}
for s in d['sonstiges']:
    ots = ot_of_label(s['ortsteil'])
    if len(ots) == 1 and ots[0] != 'umgebung':
        places[ots[0]] = {'items': s['items'], 'source': s['source']}

out = {'comment': 'Ortsteile der Stadt Kalkar mit Kirchen, Märkten, Vereinen und Treffpunkten; recherchiert am 26.10.2026, Quelle je Eintrag. Vereine aus dem Vereinsverzeichnis auf kalkar.de, ohne Privatpersonen.',
       'asOf': '2026-10-26',
       'ortsteile': [{'id': IDS[n], 'name': n} for n in OTS],
       'parishes': parishes, 'services': services, 'markets': markets,
       'places': places, 'vereine': vereine,
       'vereinePage': 'https://www.kalkar.de/vereine'}
json.dump(out, open(f'{OUT}/ortsteile.json','w'), ensure_ascii=False, indent=1)
tagged = collections.Counter('+'.join(e.get('ortsteile',['–'])) for e in seed['events'])
print('streets', len(streets), 'events', len(seed['events']), 'added', added, tagged)
print('vereine', len(vereine), collections.Counter(len(v.get('ortsteile',[])) for v in vereine))
print('markets', [(m['name'], m['ortsteil']) for m in markets])
print('places', list(places))

"""Builds the bus timetable seed of Kalkar Kompakt from VRR's GTFS feed.

    python3 -I tool/seed/build_timetable.py <unzipped GTFS folder> assets/seed

Feed: "Soll-Fahrplandaten VRR" on opendata-oepnv.de (CC BY 4.0, name VRR),
listed in the Mobilithek. Keeps only the departures at the Ortsteil stops
and their replacements in STOPS (same as lib/features/transit/departures.dart), drops a trip's
last stop (nobody boards there) and stops without boarding, and writes
assets/seed/timetable.json. Run it again after each timetable change; the
feed says how long it is valid (feed_end_date).
"""
import csv, json, sys, collections
G, OUT = sys.argv[1], sys.argv[2]
SOURCE = 'https://www.opendata-oepnv.de/ht/de/organisation/verkehrsverbuende/vrr/startseite?tx_vrrkit_view%5Bdataset_name%5D=soll-fahrplandaten-vrr&tx_vrrkit_view%5Baction%5D=details&tx_vrrkit_view%5Bcontroller%5D=View'
STOPS = ['de:05154:35649', 'de:05154:35646', 'de:05154:35662', 'de:05154:35916', 'de:05154:35929', 'de:05154:35643',
         'de:05154:35645', 'de:05154:35650', 'de:05154:35927', 'de:05154:35653', 'de:05154:35920', 'de:05154:35918',
         'de:05154:37332']  # Fachmarktzentrum, replaces Markt and Altkalkarer Str. during works
def rows(name): return csv.DictReader(open(f'{G}/{name}', encoding='utf-8-sig', newline=''))
def stop_of(stop_id): return next((s for s in STOPS if stop_id == s or stop_id.startswith(s + ':')), None)

names = {r['stop_id']: r['stop_name'] for r in rows('stops.txt')}

# Pass 1: the departures at our stops; pass 2: each of those trips' last stop.
hits = []
for r in rows('stop_times.txt'):
    s = stop_of(r['stop_id'])
    if s and r['pickup_type'] != '1':
        hits.append((r['trip_id'], int(r['stop_sequence']), s, r['departure_time'][:5], r['stop_headsign']))
trips_here = {h[0] for h in hits}
last = {}
for r in rows('stop_times.txt'):
    t = r['trip_id']
    if t in trips_here:
        seq = int(r['stop_sequence'])
        if t not in last or seq > last[t][0]: last[t] = (seq, r['stop_id'])

trips = {r['trip_id']: r for r in rows('trips.txt') if r['trip_id'] in trips_here}
lines = {r['route_id']: r['route_short_name'] for r in rows('routes.txt')}

def headsign(trip, stop_headsign):
    """The trip's sign, else its last stop with the town, as VRR's live data names it."""
    sign = stop_headsign or trips[trip]['trip_headsign']
    if sign: return sign
    end = names.get(last[trip][1], '')
    return end.split(' Bstg ')[0]

services = {}
def service_key(sid):
    return services.setdefault(sid, str(len(services)))
board = collections.defaultdict(set)
for trip, seq, stop, time, sign in hits:
    if seq == last[trip][0]: continue
    t = trips[trip]
    board[stop].add((time, lines[t['route_id']], headsign(trip, sign), service_key(t['service_id'])))

def day(d): return f'{d[:4]}-{d[4:6]}-{d[6:]}'
calendar = {}
for r in rows('calendar.txt'):
    if r['service_id'] in services:
        calendar[services[r['service_id']]] = {
            'days': ''.join(r[d] for d in ('monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday')),
            'from': day(r['start_date']), 'to': day(r['end_date']), 'add': [], 'drop': []}
for r in rows('calendar_dates.txt'):
    k = services.get(r['service_id'])
    if k is None: continue
    c = calendar.setdefault(k, {'days': '0000000', 'from': day(r['date']), 'to': day(r['date']), 'add': [], 'drop': []})
    c['add' if r['exception_type'] == '1' else 'drop'].append(day(r['date']))
feed = next(rows('feed_info.txt'))

out = {
    'comment': 'Bus-Abfahrten nach Fahrplan an den Ortsteil-Haltestellen von Kalkar, aus den Soll-Fahrplandaten des VRR (GTFS). Ohne Echtzeit. Zeiten über 24:00 gehören zum Vortag.',
    'source': SOURCE, 'license': 'CC BY 4.0', 'attribution': 'VRR',
    'retrievedAt': f"{feed['feed_version'][:4]}-{feed['feed_version'][4:6]}-{feed['feed_version'][6:]}",
    'validFrom': day(feed['feed_start_date']), 'validUntil': day(feed['feed_end_date']),
    'services': {k: calendar[k] for k in sorted(calendar, key=int)},
    'stops': {s: [list(d) for d in sorted(board[s])] for s in STOPS},
}
with open(f'{OUT}/timetable.json', 'w', encoding='utf-8') as f:
    json.dump(out, f, ensure_ascii=False, separators=(',', ':'))
print({s: len(board[s]) for s in STOPS}, len(calendar), 'services')

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/events/events_providers.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/farm_shops/farm_shop.dart';
import 'package:kalkar_kompakt/features/local/local_info.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/roads/road_works.dart';
import 'package:kalkar_kompakt/features/transit/departures.dart';

/// The kinds of points on the map, in the order of the filter.
enum MapPointKind {
  farm,
  shop,
  food,
  sport,
  kids,
  health,
  everyday,
  leisure,
  stay,
  market,
  event,
  sight,
  museum,
  church,
  stop,
  closure,
}

/// A museum or sight in Kalkar and around (`assets/seed/umgebung.json`), or
/// a sports ground (`assets/seed/sport.json`, its sport as description).
@immutable
class Sight {
  const new({
    required this.name,
    required this.isMuseum,
    this.town,
    this.address,
    this.description,
    this.descriptionEn,
    this.hoursText,
    this.website,
    this.type,
    this.category,
    this.osm,
  });

  final String name;
  final bool isMuseum;

  /// What the place is (`pharmacy`, `school` …) for its sign on the map;
  /// see tool/seed/build_alltag.py.
  final String? type;

  /// The map filter of an everyday place (`kids`, `health` …).
  final String? category;

  /// `node/123` for a place from OpenStreetMap; users report it by this.
  final String? osm;

  /// What users report this place by; null for the hand-kept sights.
  CorrectionTarget? get correctionTarget => switch (osm) {
    final String id => CorrectionTarget(CorrectionType.ort, id, name),
    null => null,
  };
  final String? town;
  final String? address;
  final String? description;
  final String? descriptionEn;
  final String? hoursText;
  final Uri? website;

  String? descriptionIn(String languageCode) =>
      languageCode == 'en' && descriptionEn != null
      ? descriptionEn
      : description;
}

/// One pin: where, what kind, and what it stands for (a [FarmShop],
/// [Market], [Church], [BusStop], [RoadWork], [Sight], or the
/// [TownEvent]s at one place).
@immutable
class MapPoint {
  const new({
    required this.kind,
    required this.lat,
    required this.lon,
    required this.title,
    required this.items,
    this.isClosed = false,
    this.line = const [],
  });

  final MapPointKind kind;

  /// A stop the buses skip for now (see [stopClosures]).
  final bool isClosed;
  final double lat;
  final double lon;
  final String title;
  final List<Object> items;

  /// The stretch of road a closure covers, drawn red; empty for a pin
  /// alone.
  final List<({double lat, double lon})> line;
}

typedef _Coords = ({double lat, double lon});

Map<String, _Coords> _places(Object? json) {
  if (json is! Map<String, Object?>) return const {};
  final places = json['places'];
  if (places is! Map<String, Object?>) return const {};
  return {
    for (final MapEntry(:key, :value) in places.entries)
      if (value case {'lat': final num lat, 'lon': final num lon})
        key: (lat: lat.toDouble(), lon: lon.toDouble()),
  };
}

/// The stretches of road in `assets/seed/orte.json` (`line`: `[lat, lon]`
/// pairs), by key.
Map<String, List<_Coords>> _lines(Object? json) {
  if (json case {'places': final Map<String, Object?> places}) {
    return {
      for (final MapEntry(:key, :value) in places.entries)
        if (value case {'line': final List<Object?> line})
          key: [
            for (final p in line)
              if (p case [final num lat, final num lon])
                (lat: lat.toDouble(), lon: lon.toDouble()),
          ],
    };
  }
  return const {};
}

/// Reads `assets/seed/umgebung.json`: museums and sights with coordinates.
List<(Sight, _Coords)> parseSights(Object? json) {
  if (json is! Map<String, Object?>) return const [];
  final list = json['places'];
  if (list is! List<Object?>) return const [];
  String? text(Object? v) => v is String && v.isNotEmpty ? v : null;
  return [
    for (final p in list.whereType<Map<String, Object?>>())
      if ((text(p['name']), p['lat'], p['lon']) case (
        final String name,
        final num lat,
        final num lon,
      ))
        (
          Sight(
            name: name,
            isMuseum: p['category'] == 'museum',
            town: text(p['town']),
            address: text(p['address']),
            description: text(p['description']),
            descriptionEn: text(p['description_en']),
            hoursText: text(p['hoursText']),
            type: text(p['type']),
            category: text(p['category']),
            osm: text(p['osm']),
            website: switch (text(p['website'])) {
              final String u when u.startsWith('https://') => Uri.tryParse(u),
              _ => null,
            },
          ),
          (lat: lat.toDouble(), lon: lon.toDouble()),
        ),
  ];
}

/// Everything the map shows. Events of the next four weeks at a known
/// place, several at one place under one pin; points without coordinates
/// stay off the map (they are in the lists).
final mapPointsProvider = FutureProvider<List<MapPoint>>((ref) async {
  final bundle = ref.watch(assetBundleProvider);
  final orte = switch (await loadSeedJson(bundle, 'assets/seed/orte.json')) {
    Ok(:final value) => value,
    Err() => null,
  };
  final places = _places(orte);
  final lines = _lines(orte);
  final sights = switch (await loadSeedJson(
    bundle,
    'assets/seed/umgebung.json',
  )) {
    Ok(:final value) => parseSights(value),
    Err() => const <(Sight, _Coords)>[],
  };
  final sport = switch (await loadSeedJson(bundle, 'assets/seed/sport.json')) {
    Ok(:final value) => parseSights(value),
    Err() => const <(Sight, _Coords)>[],
  };
  Future<List<(Sight, _Coords)>> seed(String path) async =>
      switch (await loadSeedJson(bundle, path)) {
        Ok(:final value) => parseSights(value),
        Err() => const <(Sight, _Coords)>[],
      };
  final everyday = [
    ...await seed('assets/seed/alltag.json'),
    // Around Kalkar, for a day out (tool/seed/build_umgebung.py).
    ...await seed('assets/seed/umgebung_orte.json'),
  ];
  final community = await ref.watch(communityProvider.future);
  bool isGone(Sight s) => switch (s.correctionTarget) {
    final CorrectionTarget t => community.isInactive(t.type, t.key),
    null => false,
  };
  final shops = await ref.watch(farmShopsProvider.future);
  final townShops = await ref.watch(townShopsProvider.future);
  final food = await ref.watch(foodPlacesProvider.future);
  final info = await ref.watch(localInfoProvider.future);
  final events = ref.watch(upcomingEventsProvider).value ?? const [];
  final works = ref.watch(roadsProvider).value?.value.works ?? const [];
  final now = ref.watch(clockProvider).now();

  final points = <MapPoint>[];
  void add(MapPointKind kind, _Coords? at, String title, Object item) {
    if (at != null) {
      points.add(
        MapPoint(
          kind: kind,
          lat: at.lat,
          lon: at.lon,
          title: title,
          items: [item],
        ),
      );
    }
  }

  for (final s in shops) {
    final (lat, lon) = (s.lat, s.lon);
    if (lat != null && lon != null) {
      add(MapPointKind.farm, (lat: lat, lon: lon), s.name, s);
    }
  }
  for (final s in townShops) {
    final (lat, lon) = (s.lat, s.lon);
    if (lat != null && lon != null) {
      add(MapPointKind.shop, (lat: lat, lon: lon), s.name, s);
    }
  }
  for (final f in food) {
    final (lat, lon) = (f.lat, f.lon);
    if (lat != null && lon != null) {
      add(MapPointKind.food, (lat: lat, lon: lon), f.name, f);
    }
  }
  for (final m in info.markets.where((m) => m.isRegular)) {
    add(MapPointKind.market, places['ort:${m.place}'], m.name, m);
  }
  for (final (church, _) in info.churchesIn(null)) {
    add(
      MapPointKind.church,
      places['kirche:${church.name}'],
      church.name,
      church,
    );
  }
  final today = CalendarDate.of(now);
  for (final stop in {...ortsteilStops.values, fachmarktzentrum}) {
    final at = places['haltestelle:${stop.id}'];
    if (at == null) continue;
    points.add(
      MapPoint(
        kind: MapPointKind.stop,
        lat: at.lat,
        lon: at.lon,
        title: stop.name,
        items: [stop],
        isClosed: closureOf(stop, today) != null,
      ),
    );
  }
  // Works with a stretch from the source sit at its middle; hand-kept ones
  // at their place in orte.json (with its stretch, when it has one).
  for (final w in works) {
    final key = 'sperrung:${w.road}|${w.title}';
    final line = w.line.isNotEmpty ? w.line : lines[key] ?? const [];
    final at = line.isNotEmpty ? line[line.length ~/ 2] : places[key];
    if (at == null) continue;
    points.add(
      MapPoint(
        kind: MapPointKind.closure,
        lat: at.lat,
        lon: at.lon,
        title: w.title,
        items: [w],
        line: line,
      ),
    );
  }
  // The category of each everyday place picks its filter.
  final categories = <String, MapPointKind>{
    'kids': MapPointKind.kids,
    'health': MapPointKind.health,
    'everyday': MapPointKind.everyday,
    'leisure': MapPointKind.leisure,
    'stay': MapPointKind.stay,
    'shop': MapPointKind.shop,
    'food': MapPointKind.food,
    'sport': MapPointKind.sport,
    'sight': MapPointKind.sight,
    'museum': MapPointKind.museum,
  };
  for (final (place, at) in everyday) {
    if (isGone(place)) continue;
    if (categories[place.category] case final MapPointKind kind) {
      add(kind, at, place.name, place);
    }
  }
  for (final (place, at) in sport) {
    if (isGone(place)) continue;
    add(MapPointKind.sport, at, place.name, place);
  }
  for (final (sight, at) in sights) {
    add(
      sight.isMuseum ? MapPointKind.museum : MapPointKind.sight,
      at,
      sight.name,
      sight,
    );
  }
  final soon = now.add(const Duration(days: 28));
  final byPlace = <String, List<TownEvent>>{};
  for (final e in events) {
    final place = e.place;
    if (place == null || e.start.isAfter(soon)) continue;
    if (places.containsKey('ort:$place')) {
      byPlace.putIfAbsent(place, () => []).add(e);
    }
  }
  for (final MapEntry(key: place, value: list) in byPlace.entries) {
    final at = places['ort:$place']!;
    points.add(
      MapPoint(
        kind: MapPointKind.event,
        lat: at.lat,
        lon: at.lon,
        title: list.first.title,
        items: List.unmodifiable(list),
      ),
    );
  }
  return List.unmodifiable(points);
});

/// Pins that would cover each other on the screen, as one with how many it
/// holds.
@immutable
class MapCluster {
  const new({required this.lat, required this.lon, required this.points});

  final double lat;
  final double lon;
  final List<MapPoint> points;

  MapPoint get first => points.first;
  int get count => points.length;

  /// Whether all are of one kind, so its sign can stand for them.
  bool get isOneKind => points.every((p) => p.kind == first.kind);
}

/// The zoom the bundles are made for: in half steps, so pins do not regroup
/// all the time; null close in, where every pin stands alone.
double? clusterStep(double zoom) =>
    zoom >= 16 ? null : (zoom * 2).floorToDouble() / 2;

/// How far apart two pins stay at least, in logical pixels: a pin and its
/// count.
const double clusterDistance = 48;

/// [points] bundled so that at zoom [step] no two pins cover each other.
/// Bus stops and closures always stand alone (they matter one by one).
List<MapCluster> clusterPoints(List<MapPoint> points, double? step) {
  if (step == null) {
    return [
      for (final p in points) MapCluster(lat: p.lat, lon: p.lon, points: [p]),
    ];
  }
  // Web Mercator, flat enough within one town: pixels per degree at 51.7°.
  final x = 512 * math.pow(2, step) / 360;
  final y = x / math.cos(51.74 * math.pi / 180);
  final singles = <MapCluster>[];
  final groups = <({double lat, double lon, List<MapPoint> points})>[];
  for (final p in points) {
    if (p.kind == MapPointKind.stop || p.kind == MapPointKind.closure) {
      singles.add(MapCluster(lat: p.lat, lon: p.lon, points: [p]));
      continue;
    }
    final near = groups.indexWhere((g) {
      final dx = (g.lon - p.lon) * x;
      final dy = (g.lat - p.lat) * y;
      return dx * dx + dy * dy < clusterDistance * clusterDistance;
    });
    // The first pin of a bundle keeps its place, so bundles stay apart.
    if (near < 0) {
      groups.add((lat: p.lat, lon: p.lon, points: [p]));
    } else {
      groups[near].points.add(p);
    }
  }
  return [
    ...singles,
    for (final g in groups)
      MapCluster(lat: g.lat, lon: g.lon, points: List.unmodifiable(g.points)),
  ];
}

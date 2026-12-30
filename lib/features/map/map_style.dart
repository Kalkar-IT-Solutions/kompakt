import 'dart:convert';
import 'dart:ui';

import 'package:horizont/horizont.dart';

/// Where the map's tiles and glyphs live: generated from OpenStreetMap for
/// Kalkar and around (tool/map/README.md) and served with the landing page.
/// A build can point elsewhere with `--dart-define=KALKAR_MAP_BASE_URL=…`.
const String kalkarMapBaseUrl = String.fromEnvironment(
  'KALKAR_MAP_BASE_URL',
  defaultValue: 'https://kalkar-it.de/karte',
);

/// The area the tiles cover (west, south, east, north).
const List<double> kalkarMapBounds = [6.10, 51.62, 6.52, 51.86];

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// A quiet map in the neutrals of Horizont: land in the page's tone, water
/// and woods faintly tinted, roads as lines, place names in the text
/// colours. Light or dark with the app. OpenMapTiles schema.
String kalkarMapStyle(HorizontColors c, {required bool isDark}) {
  final water = isDark ? '#22343D' : '#CFDDE5';
  final wood = isDark ? '#1F2A20' : '#E1E8D8';
  final grass = isDark ? '#212720' : '#E9EDE2';
  final road = isDark ? '#3A3C36' : '#FFFFFF';
  final major = isDark ? '#55574F' : '#F6E9C4';
  final casing = _hex(c.lineStrong);
  final majorCasing = isDark ? '#6A6C63' : '#D8C391';
  const font = ['Noto Sans Regular'];
  Map<String, Object?> line(
    String id,
    List<Object?> filter,
    String color,
    List<Object?> width, {
    String source = 'transportation',
  }) => {
    'id': id,
    'type': 'line',
    'source': 'omt',
    'source-layer': source,
    'filter': filter,
    'layout': {'line-cap': 'round', 'line-join': 'round'},
    'paint': {'line-color': color, 'line-width': width},
  };
  List<Object?> zoomed(double z10, double z18) => [
    'interpolate',
    ['exponential', 1.6],
    ['zoom'],
    10,
    z10,
    18,
    z18,
  ];
  final majorRoads = [
    'in',
    'class',
    'motorway',
    'trunk',
    'primary',
    'secondary',
  ];
  final minorRoads = ['in', 'class', 'tertiary', 'minor', 'service'];
  return jsonEncode({
    'version': 8,
    'name': 'Kalkar Kompakt',
    'glyphs': '$kalkarMapBaseUrl/fonts/{fontstack}/{range}.pbf',
    'sources': {
      'omt': {
        'type': 'vector',
        'tiles': ['$kalkarMapBaseUrl/kalkar/{z}/{x}/{y}.pbf'],
        'minzoom': 0,
        'maxzoom': 14,
        'bounds': kalkarMapBounds,
        'attribution': '© OpenStreetMap-Mitwirkende',
      },
    },
    'layers': [
      {
        'id': 'background',
        'type': 'background',
        'paint': {'background-color': _hex(c.bg)},
      },
      {
        'id': 'landcover-wood',
        'type': 'fill',
        'source': 'omt',
        'source-layer': 'landcover',
        'filter': ['==', 'class', 'wood'],
        'paint': {'fill-color': wood},
      },
      {
        'id': 'landcover-grass',
        'type': 'fill',
        'source': 'omt',
        'source-layer': 'landcover',
        'filter': ['in', 'class', 'grass', 'wetland'],
        'paint': {'fill-color': grass},
      },
      {
        'id': 'landuse-town',
        'type': 'fill',
        'source': 'omt',
        'source-layer': 'landuse',
        'filter': ['in', 'class', 'residential', 'commercial', 'retail'],
        'paint': {'fill-color': _hex(c.sunken)},
      },
      {
        'id': 'park',
        'type': 'fill',
        'source': 'omt',
        'source-layer': 'park',
        'paint': {'fill-color': grass},
      },
      {
        'id': 'water',
        'type': 'fill',
        'source': 'omt',
        'source-layer': 'water',
        'paint': {'fill-color': water},
      },
      line(
        'waterway',
        ['==', r'$type', 'LineString'],
        water,
        zoomed(0.6, 3),
        source: 'waterway',
      ),
      {
        'id': 'building',
        'type': 'fill',
        'source': 'omt',
        'source-layer': 'building',
        'minzoom': 14,
        'paint': {'fill-color': _hex(c.line), 'fill-opacity': 0.6},
      },
      line(
        'road-path',
        ['in', 'class', 'path', 'track'],
        casing,
        zoomed(0.3, 1.5),
      ),
      line('road-minor-casing', minorRoads, casing, zoomed(1.4, 12)),
      line('road-major-casing', majorRoads, majorCasing, zoomed(2.6, 18)),
      line('road-minor', minorRoads, road, zoomed(0.8, 10)),
      line('road-major', majorRoads, major, zoomed(1.6, 15)),
      line('rail', ['==', 'class', 'rail'], _hex(c.textFaint), zoomed(0.6, 2)),
      {
        'id': 'water-name',
        'type': 'symbol',
        'source': 'omt',
        'source-layer': 'water_name',
        'layout': {
          'text-field': [
            'coalesce',
            ['get', 'name:de'],
            ['get', 'name'],
          ],
          'text-font': ['Noto Sans Italic'],
          'text-size': 12,
          'symbol-placement': 'line',
        },
        'paint': {
          'text-color': isDark ? '#7FA3B5' : '#557A8C',
          'text-halo-color': _hex(c.bg),
          'text-halo-width': 1.2,
        },
      },
      {
        'id': 'road-name',
        'type': 'symbol',
        'source': 'omt',
        'source-layer': 'transportation_name',
        'minzoom': 14,
        'layout': {
          'text-field': [
            'coalesce',
            ['get', 'name:de'],
            ['get', 'name'],
          ],
          'text-font': font,
          'text-size': 11,
          'symbol-placement': 'line',
        },
        'paint': {
          'text-color': _hex(c.textMuted),
          'text-halo-color': _hex(c.bg),
          'text-halo-width': 1.4,
        },
      },
      {
        'id': 'place',
        'type': 'symbol',
        'source': 'omt',
        'source-layer': 'place',
        'filter': [
          'in',
          'class',
          'city',
          'town',
          'village',
          'suburb',
          'hamlet',
        ],
        'layout': {
          'text-field': [
            'coalesce',
            ['get', 'name:de'],
            ['get', 'name'],
          ],
          'text-font': ['Noto Sans Medium'],
          'text-size': [
            'match',
            ['get', 'class'],
            ['city', 'town'],
            16,
            'village',
            13,
            11,
          ],
        },
        'paint': {
          'text-color': _hex(c.text),
          'text-halo-color': _hex(c.bg),
          'text-halo-width': 1.6,
        },
      },
    ],
  });
}

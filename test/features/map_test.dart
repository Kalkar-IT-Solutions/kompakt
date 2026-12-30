import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/features/map/map_points.dart';
import 'package:kalkar_kompakt/features/map/map_style.dart';
import 'package:kalkar_kompakt/features/map/map_topics.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// Opens the sheet with every topic and chooses one.
Future<void> chooseTopic(WidgetTester tester, String name) async {
  await tester.tap(find.bySemanticsLabel('Auf der Karte zeigen'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, name));
  await tester.pumpAndSettle();
}

/// A place on the plain list that stands in for the map.
Finder pin(String title) => find.widgetWithText(TextButton, title);

void main() {
  test('the style points at the self-hosted tiles and glyphs', () {
    expect(kalkarMapBaseUrl, 'https://kalkar-it.de/karte');
    expect(kalkarMapBounds, [6.10, 51.62, 6.52, 51.86]);
  });

  Future<void> openMap(WidgetTester tester, {double width = 390}) => pumpApp(
    tester,
    size: Size(width, 9000),
    route: AppRoutes.map,
    overrides: testOverrides(),
  );

  testWidgets('the overview is small: no shops, stops or churches', (
    tester,
  ) async {
    await openMap(tester);
    expect(pin('Raadts Hofladen'), findsOneWidget);
    expect(pin('Netto Marken-Discount'), findsNothing);
    expect(pin('Nicolai-Apotheke'), findsNothing);
    await tester.tap(pin('Raadts Hofladen'));
    await tester.pumpAndSettle();
    // One place: its details are open at once.
    expect(find.text('Griether Straße 189, 47546 Kalkar'), findsOneWidget);
  });

  testWidgets('one topic at a time; a second tap leads back', (tester) async {
    await openMap(tester);
    await tester.tap(find.text('Einkaufen'));
    await tester.pumpAndSettle();
    expect(pin('Netto Marken-Discount'), findsOneWidget);
    await unfold(tester, 'Ausflüge');
    await tester.pumpAndSettle();
    expect(pin('Netto Marken-Discount'), findsNothing);
    expect(pin('Raadts Hofladen'), findsNothing);
    await unfold(tester, 'Ausflüge');
    await tester.pumpAndSettle();
    expect(pin('Raadts Hofladen'), findsOneWidget);
  });

  for (final width in [390.0, 1024.0]) {
    testWidgets('at $width four topics stand on the map, the rest in the '
        'sheet', (tester) async {
      await openMap(tester, width: width);
      for (final name in ['Einkaufen', 'Essen', 'Bus', 'Ausflüge']) {
        expect(find.text(name), findsWidgets);
      }
      expect(find.text('Gesundheit'), findsNothing);
      await chooseTopic(tester, 'Gesundheit');
      expect(pin('Nicolai-Apotheke'), findsOneWidget);
      // The chosen one joins the line, so it can be left again.
      await tester.tap(find.text('Gesundheit'));
      await tester.pumpAndSettle();
      expect(find.text('Gesundheit'), findsNothing);
      expect(pin('Nicolai-Apotheke'), findsNothing);
    });
  }

  testWidgets('a link opens the map with its topic', (tester) async {
    await pumpApp(
      tester,
      size: const Size(390, 9000),
      route: '${AppRoutes.map}?thema=gesundheit',
      overrides: testOverrides(),
    );
    expect(pin('Nicolai-Apotheke'), findsOneWidget);
    expect(pin('Raadts Hofladen'), findsNothing);
  });

  test('every kind is in a topic', () {
    final kinds = {
      for (final t in MapTopic.values)
        if (t != MapTopic.overview) ...t.kinds,
    };
    expect(kinds, MapPointKind.values.toSet());
  });

  testWidgets('sports grounds are under family and sport', (tester) async {
    await openMap(tester);
    await chooseTopic(tester, 'Familie und Sport');
    expect(pin('SV 1949 GRIETH'), findsOneWidget);
  });

  testWidgets('a place from OSM can be reported from its sheet', (
    tester,
  ) async {
    await openMap(tester);
    await chooseTopic(tester, 'Gesundheit');
    await tester.tap(pin('Nicolai-Apotheke'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Änderung melden: Nicolai-Apotheke'), findsOneWidget);
  });

  test('sights need a name and coordinates', () {
    final sights = parseSights({
      'places': [
        {
          'name': 'Museum Schloss Moyland',
          'category': 'museum',
          'lat': 51.75,
          'lon': 6.22,
          'website': 'https://www.moyland.de/',
        },
        {'name': 'ohne Ort', 'category': 'sight'},
      ],
    });
    expect(sights, hasLength(1));
    expect(sights.single.$1.isMuseum, isTrue);
  });

  test(
    'bundled pins never cover each other; stops and closures stay alone',
    () {
      MapPoint at(MapPointKind kind, double lat, double lon) => MapPoint(
        kind: kind,
        lat: lat,
        lon: lon,
        title: '$lat',
        items: const [],
      );
      final points = [
        at(MapPointKind.food, 51.7390, 6.2920),
        at(MapPointKind.food, 51.7391, 6.2925),
        at(MapPointKind.farm, 51.7392, 6.2921),
        at(MapPointKind.farm, 51.7600, 6.2921),
        at(MapPointKind.stop, 51.7393, 6.2922),
        at(MapPointKind.stop, 51.7393, 6.2923),
      ];
      expect(clusterStep(12.7), 12.5);
      expect(clusterStep(16), isNull);
      final mid = clusterPoints(points, clusterStep(12.5));
      expect(mid.map((c) => c.count).toList()..sort(), [1, 1, 1, 3]);
      expect(mid.firstWhere((c) => c.count == 3).isOneKind, isFalse);
      expect(clusterPoints(points, null), hasLength(6));
    },
  );
}

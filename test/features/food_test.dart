import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/features/farm_shops/farm_shop.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  test('the bundled places to eat are food kinds with a place', () {
    final places = parseFoodPlaces(
      jsonDecode(File('assets/seed/gastro.json').readAsStringSync()),
    );
    expect(places, isNotEmpty);
    expect(places.every((p) => p.kind.isFood), isTrue);
    expect(places.every((p) => p.lat != null && p.ortsteil != null), isTrue);
    expect(
      parseFoodPlaces({
        'shops': [
          {'name': 'Hof', 'kind': 'hofladen'},
          {'name': 'Café', 'kind': 'cafe'},
        ],
      }).single.name,
      'Café',
    );
  });

  testWidgets('Essen & Trinken: by Ortsteil, open now, with websites', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(390, 9000),
      route: AppRoutes.food,
      overrides: testOverrides(),
    );
    await showAll(tester);
    expect(find.text("GIANNI'S Restaurant & Pizzeria"), findsOneWidget);
    // Monday 19:00: Gianni's is open till 22, the Ratskeller has its day off.
    expect(find.text('Jetzt geöffnet · bis 22:00'), findsWidgets);
    expect(find.text('Ratskeller im Rathaus'), findsOneWidget);
    await unfold(tester, "GIANNI'S Restaurant & Pizzeria");
    expect(find.text('Webseite'), findsOneWidget);
  });

  testWidgets('the chosen Ortsteil comes first', (tester) async {
    await pumpApp(
      tester,
      size: const Size(390, 9000),
      route: AppRoutes.food,
      overrides: testOverrides(ortsteil: 'wissel'),
    );
    expect(find.text('Ratskeller im Rathaus'), findsNothing);
    await unfold(tester, 'Im übrigen Kalkar');
    final wissel = tester.getTopLeft(find.text('Restaurant Zum Schwan')).dy;
    final kalkar = tester.getTopLeft(find.text('Ratskeller im Rathaus')).dy;
    expect(wissel, lessThan(kalkar));
  });

  testWidgets('the start page has a tile for food and drink', (tester) async {
    await pumpApp(tester, size: const Size(390, 3000));
    expect(find.text('Essen & Trinken'), findsOneWidget);
    await tester.tap(find.text('Essen & Trinken'));
    await tester.pumpAndSettle();
    await showAll(tester);
    expect(find.text("GIANNI'S Restaurant & Pizzeria"), findsOneWidget);
  });

  test('profiles on Instagram and Facebook are read as links', () {
    final place = parseFoodPlaces({
      'shops': [
        {
          'name': 'Neue Mitte',
          'kind': 'cafe',
          'instagram': 'https://www.instagram.com/neuemitteappeldorn/',
          'facebook': 'http://unsicher.example',
        },
      ],
    }).single;
    expect(place.instagram?.host, 'www.instagram.com');
    expect(place.facebook, isNull);
  });
}

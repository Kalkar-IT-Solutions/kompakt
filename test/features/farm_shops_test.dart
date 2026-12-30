import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/farm_shops/farm_shop.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  final seed = parseFarmShops(
    jsonDecode(File('assets/seed/hoflaeden.json').readAsStringSync()),
  );

  test('the seed: every shop has a kind, an address and what it sells', () {
    expect(seed, isNotEmpty);
    for (final s in seed) {
      expect(s.address, isNotNull, reason: s.name);
      expect(s.products, isNotEmpty, reason: s.name);
      expect(s.website?.scheme ?? 'https', 'https', reason: s.name);
    }
    expect(seed.where((s) => s.ortsteil == 'umgebung'), isNotEmpty);
  });

  test('a confirmed report becomes a farm shop', () {
    final data = parseCommunity({
      'items': [
        {
          'id': 'h1',
          'kind': 'hofladen',
          'payload': {
            'name': 'Eierhäuschen am Deich',
            'kind': 'selbstbedienung',
            'products': ['Eier'],
            'ortsteil': 'wissel',
          },
        },
      ],
    })!;
    final shop = data.farmShops.single;
    expect(shop.kind, FarmShopKind.selbstbedienung);
    expect(shop.isReported, isTrue);
    expect(shop.ortsteil, 'wissel');
  });

  testWidgets('Einkaufen: markets and farm shops, the chosen Ortsteil first', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(390, 9000),
      route: AppRoutes.shopping,
      overrides: testOverrides(ortsteil: 'grieth'),
    );
    expect(find.text('Raadts Hofladen'), findsOneWidget);
    expect(find.text('Hof Messing'), findsNothing);
    await unfold(tester, 'In der Nähe');
    // Monday 19:00: closed, opens Tuesday at 8.
    expect(find.text('Geschlossen · öffnet Di. 27.10., 08:00'), findsWidgets);
    expect(find.text('Hof Messing'), findsOneWidget);
    expect(find.text('rund um die Uhr'), findsOneWidget);
    expect(find.text('Hofladen eintragen'), findsOneWidget);
    final grieth = tester.getTopLeft(find.text('Raadts Hofladen')).dy;
    final lindchen = tester.getTopLeft(find.text('Bauernmarkt Lindchen')).dy;
    expect(grieth, lessThan(lindchen));
  });

  testWidgets('Einkaufen: the shops of the town, open now, with websites', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(390, 9000),
      route: AppRoutes.shopping,
      overrides: testOverrides(),
    );
    expect(find.text('Geschäfte'), findsOneWidget);
    await showAll(tester);
    // Monday 19:00: Netto is open till 22, the butcher has closed.
    expect(find.text('Netto Marken-Discount'), findsOneWidget);
    expect(find.text('Jetzt geöffnet · bis 22:00'), findsWidgets);
    expect(find.text('Schinken Arntz'), findsOneWidget);
    expect(find.text('Webseite'), findsNothing);
    await unfold(tester, 'Netto Marken-Discount');
    expect(find.text('Webseite'), findsOneWidget);
    // The farms just outside Kalkar.
    await unfold(tester, 'In der Nähe');
    expect(find.text('Hofladen Höhnshof'), findsOneWidget);
    expect(find.text('Brucher Lädchen'), findsOneWidget);
  });

  test('town shops leave out farm kinds; farm reports only farm kinds', () {
    final shops = parseTownShops({
      'shops': [
        {'name': 'Netto', 'kind': 'supermarkt'},
        {'name': 'Verirrt', 'kind': 'hofladen'},
      ],
    });
    expect(shops.single.name, 'Netto');
    expect(FarmShopKind.supermarkt.isFarm, isFalse);
    expect(FarmShopKind.hofcafe.isFarm, isTrue);
  });
}

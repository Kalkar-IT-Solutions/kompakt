import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

CommunityData _corrections(List<Map<String, Object?>> items) => parseCommunity({
  'items': [
    for (final (i, p) in items.indexed)
      {'id': 'c$i', 'kind': 'correction', 'payload': p},
  ],
})!;

void main() {
  test('the newest correction of an entry wins', () {
    final data = _corrections([
      {
        'target': {'type': 'hofladen', 'key': 'raadtshofladen', 'name': 'R'},
        'change': 'changed',
        'note': 'Sa bis 14 Uhr',
      },
      {
        'target': {'type': 'hofladen', 'key': 'raadtshofladen', 'name': 'R'},
        'change': 'inactive',
      },
    ]);
    final c = data.correctionOf(CorrectionType.hofladen, 'raadtshofladen')!;
    expect(c.isInactive, isFalse);
    expect(c.note, 'Sa bis 14 Uhr');
    expect(farmShopKey('Raadts Hofladen'), 'raadtshofladen');
  });

  testWidgets('a shop confirmed as closed drops out, a change shows', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(390, 5000),
      route: AppRoutes.shopping,
      overrides: testOverrides(
        community: FakeCommunityRepository(
          data: _corrections([
            {
              'target': {
                'type': 'hofladen',
                'key': farmShopKey('Hof Messing'),
                'name': 'Hof Messing',
              },
              'change': 'inactive',
            },
            {
              'target': {
                'type': 'hofladen',
                'key': farmShopKey('Raadts Hofladen'),
                'name': 'Raadts Hofladen',
              },
              'change': 'changed',
              'note': 'Samstags jetzt bis 14 Uhr',
            },
          ]),
        ),
      ),
    );
    await showAll(tester);
    expect(find.text('Hof Messing'), findsNothing);
    expect(
      find.text('Hinweis von Nutzern: Samstags jetzt bis 14 Uhr'),
      findsOneWidget,
    );
  });

  testWidgets('a change is reported from the entry', (tester) async {
    final community = FakeCommunityRepository();
    await pumpApp(
      tester,
      size: const Size(390, 5000),
      route: AppRoutes.shopping,
      overrides: testOverrides(community: community),
    );
    await showAll(tester);
    await unfold(tester, 'Raadts Hofladen');
    await tester.tap(find.bySemanticsLabel('Änderung melden: Raadts Hofladen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Angaben stimmen nicht'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Senden'));
    await tester.pumpAndSettle();
    expect(community.submitted, isEmpty, reason: 'a change needs a note');
    await tester.enterText(find.byType(TextFormField), 'Neue Zeiten');
    await tester.tap(find.text('Senden'));
    await tester.pumpAndSettle();
    final (kind, payload) = community.submitted.single;
    expect(kind, ReportKind.correction);
    expect(payload, {
      'target': {
        'type': 'hofladen',
        'key': 'raadtshofladen',
        'name': 'Raadts Hofladen',
      },
      'change': 'changed',
      'note': 'Neue Zeiten',
    });
  });

  test('open corrections are read by target', () {
    final open = parseOpenCorrections({
      'corrections': [
        {
          'id': 'a',
          'type': 'hofladen',
          'key': 'broedjebackwaren',
          'change': 'inactive',
          'note': null,
        },
        {'id': 'b', 'type': 'hofladen'},
      ],
    });
    expect(open.keys, ['hofladen:broedjebackwaren']);
    expect(open.values.single.isInactive, isTrue);
  });

  testWidgets('an entry with an open correction asks everyone', (tester) async {
    final community = FakeCommunityRepository(
      open: {
        'hofladen:${farmShopKey("Bröd'je Backwaren")}': const OpenCorrection(
          id: 'r1',
          isInactive: true,
        ),
      },
    );
    await pumpApp(
      tester,
      size: const Size(390, 9000),
      route: AppRoutes.shopping,
      overrides: testOverrides(community: community),
    );
    await showAll(tester);
    expect(find.textContaining('Gemeldet: Geschlossen'), findsOneWidget);
    await tester.tap(find.text('Stimmt').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Gemeldet: Geschlossen'), findsNothing);
    expect(find.text('Danke fürs Prüfen.'), findsOneWidget);
  });
}

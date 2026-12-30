import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/community/flag_sheet.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../helpers.dart';

final CommunityData _data = parseCommunity({
  'items': [
    {
      'id': 'e1',
      'kind': 'event',
      'payload': {'title': 'Laternenbasteln', 'date': '2026-11-02'},
    },
    {
      'id': 'r1',
      'kind': 'roadwork',
      'payload': {'place': 'Kesselstraße', 'closed': true},
    },
    {
      'id': 'v1',
      'kind': 'verein',
      'payload': {'name': 'Boule-Freunde', 'category': 'Sport'},
    },
    {
      'id': 'h1',
      'kind': 'hofladen',
      'payload': {
        'name': 'Hof Testwiese',
        'kind': 'hofladen',
        'products': ['Eier'],
      },
    },
    {
      'id': 'c1',
      'kind': 'correction',
      'payload': {
        'target': {
          'type': 'hofladen',
          'key': farmShopKey('Raadts Hofladen'),
          'name': 'Raadts Hofladen',
        },
        'change': 'changed',
        'note': 'Neue Zeiten',
      },
    },
  ],
})!;

class _BlockedStorage extends FakeHiddenReportsRepository {
  @override
  Future<Set<String>> load() async => throw StateError('blocked');
}

Future<void> _pump(
  WidgetTester tester,
  String route,
  FakeCommunityRepository community,
  FakeHiddenReportsRepository hidden,
) => pumpApp(
  tester,
  size: const Size(390, 9000),
  route: route,
  overrides: testOverrides(community: community, hiddenReports: hidden),
);

void main() {
  test('hidden reports leave every kind of entry', () {
    expect(_data.without(const {}).events, hasLength(1));
    final rest = _data.without({'e1', 'r1', 'v1', 'h1', 'c1'});
    expect(rest.events, isEmpty);
    expect(rest.roadWorks, isEmpty);
    expect(rest.vereine, isEmpty);
    expect(rest.farmShops, isEmpty);
    expect(rest.corrections, isEmpty);
    expect(_data.without({'e1'}).roadWorks, hasLength(1));
  });

  test('hidden reports survive a restart', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await PrefsHiddenReportsRepository(SharedPreferencesAsync())
        .save({'e1', 'r1'});
    expect(
      await PrefsHiddenReportsRepository(SharedPreferencesAsync()).load(),
      {'e1', 'r1'},
    );
  });

  testWidgets('an event of a user is reported and gone', (tester) async {
    final community = FakeCommunityRepository(data: _data);
    final hidden = FakeHiddenReportsRepository();
    await _pump(tester, AppRoutes.events, community, hidden);
    await unfold(tester, 'Laternenbasteln');
    await tester.tap(
      find.bySemanticsLabel('Melden oder ausblenden: Laternenbasteln'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Werbung oder Spam'));
    await tester.tap(find.widgetWithText(FilledButton, 'Melden'));
    await tester.pumpAndSettle();
    expect(community.flags, [('e1', FlagReason.spam)]);
    expect(hidden.ids, {'e1'});
    expect(find.text('Laternenbasteln'), findsNothing);
    expect(
      find.text('Danke. Der Eintrag ist gemeldet und ausgeblendet.'),
      findsOneWidget,
    );
  });

  testWidgets('blocked storage does not take the events away', (tester) async {
    await _pump(
      tester,
      AppRoutes.events,
      FakeCommunityRepository(data: _data),
      _BlockedStorage(),
    );
    expect(find.text('Laternenbasteln'), findsOneWidget);
  });

  testWidgets('hiding alone sends nothing', (tester) async {
    final community = FakeCommunityRepository(data: _data);
    final hidden = FakeHiddenReportsRepository();
    await _pump(tester, AppRoutes.shopping, community, hidden);
    await showAll(tester);
    await unfold(tester, 'Hof Testwiese');
    await tester.tap(
      find.bySemanticsLabel('Melden oder ausblenden: Hof Testwiese'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nur ausblenden'));
    await tester.pumpAndSettle();
    expect(community.flags, isEmpty);
    expect(hidden.ids, {'h1'});
    expect(find.text('Hof Testwiese'), findsNothing);
  });

  testWidgets('without network the entry stays and says why', (tester) async {
    final hidden = FakeHiddenReportsRepository();
    await _pump(
      tester,
      AppRoutes.roads,
      FakeCommunityRepository(
        data: _data,
        flagAnswer: const Err(StatusFailure(500)),
      ),
      hidden,
    );
    await unfold(tester, 'Kesselstraße');
    await tester.tap(
      find.bySemanticsLabel('Melden oder ausblenden: Kesselstraße'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Melden'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(FlagSheet),
        matching: find.textContaining('Senden hat nicht geklappt'),
      ),
      findsOneWidget,
    );
    expect(hidden.ids, isEmpty);
  });

  testWidgets('a club offers both ways in its menu', (tester) async {
    final hidden = FakeHiddenReportsRepository();
    await _pump(
      tester,
      AppRoutes.vereine,
      FakeCommunityRepository(data: _data),
      hidden,
    );
    await unfold(tester, 'Sport');
    await showAll(tester);
    await tester.tap(find.byTooltip('Weitere Aktionen: Boule-Freunde'));
    await tester.pumpAndSettle();
    expect(find.text('Änderung melden'), findsOneWidget);
    await tester.tap(find.text('Melden oder ausblenden'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nur ausblenden'));
    await tester.pumpAndSettle();
    expect(find.text('Boule-Freunde'), findsNothing);
  });

  testWidgets('a note of a user can be hidden, the entry stays', (
    tester,
  ) async {
    await _pump(
      tester,
      AppRoutes.shopping,
      FakeCommunityRepository(data: _data),
      FakeHiddenReportsRepository(),
    );
    await showAll(tester);
    await tester.tap(find.byTooltip('Melden oder ausblenden: Neue Zeiten'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nur ausblenden'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Neue Zeiten'), findsNothing);
    expect(find.text('Raadts Hofladen'), findsOneWidget);
  });

  testWidgets('an unconfirmed report can be reported from the check', (
    tester,
  ) async {
    final community = FakeCommunityRepository(
      pending: const PendingReport(
        id: 'p1',
        kind: ReportKind.event,
        payload: {'title': 'Unfug', 'date': '2026-11-14'},
      ),
    );
    final hidden = FakeHiddenReportsRepository();
    await _pump(tester, AppRoutes.events, community, hidden);
    await tester.tap(find.text('Melden oder ausblenden'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Melden'));
    await tester.pumpAndSettle();
    expect(community.flags, [('p1', FlagReason.offensive)]);
    expect(find.text('Unfug'), findsNothing);
  });

  testWidgets('"Mitmachen" brings hidden entries back', (tester) async {
    final hidden = FakeHiddenReportsRepository({'e1'});
    await _pump(
      tester,
      AppRoutes.report,
      FakeCommunityRepository(data: _data),
      hidden,
    );
    await tester.tap(find.text('Ausgeblendetes wieder zeigen'));
    await tester.pumpAndSettle();
    expect(hidden.ids, isEmpty);
    expect(find.text('Ausgeblendetes wieder zeigen'), findsNothing);
  });
}

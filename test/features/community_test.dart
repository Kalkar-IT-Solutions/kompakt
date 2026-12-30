import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  test('confirmed reports become events, closures and clubs', () {
    final data = parseCommunity({
      'items': [
        {
          'id': 'i1',
          'kind': 'event',
          'payload': {
            'title': 'Martinszug',
            'date': '2026-11-09',
            'time': '17:45',
            'ortsteil': 'hoennepel',
          },
        },
        {
          'id': 'i2',
          'kind': 'roadwork',
          'payload': {'place': 'Kesselstraße', 'closed': true},
        },
        {
          'id': 'i3',
          'kind': 'verein',
          'payload': {
            'name': 'BSV Beispiel',
            'category': 'Sport',
            'url': 'https://example.org',
          },
        },
        {'id': 'i4', 'kind': 'event', 'payload': <String, Object?>{}},
      ],
    })!;
    expect(data.events.single.start, DateTime(2026, 11, 9, 17, 45));
    expect(data.events.single.isReported, isTrue);
    expect(data.events.single.ortsteile, ['hoennepel']);
    expect(data.roadWorks.single.isClosure, isTrue);
    expect(data.vereine.single.website, Uri.parse('https://example.org'));
  });

  testWidgets('Termine: a confirmed report shows, marked as such', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(390, 4000),
      route: AppRoutes.events,
      overrides: testOverrides(
        community: FakeCommunityRepository(
          data: parseCommunity({
            'items': [
              {
                'id': 'i5',
                'kind': 'event',
                'payload': {'title': 'Laternenbasteln', 'date': '2026-11-02'},
              },
            ],
          })!,
        ),
      ),
    );
    final row = find.widgetWithText(EventRow, 'Laternenbasteln');
    expect(row, findsOneWidget);
    expect(
      find.descendant(
        of: row,
        matching: find.textContaining('von Nutzern gemeldet'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Termine: asks once, sends the answer, says thanks', (
    tester,
  ) async {
    final community = FakeCommunityRepository(
      pending: const PendingReport(
        id: 'r1',
        kind: ReportKind.event,
        payload: {'title': 'Flohmarkt Appeldorn', 'date': '2026-11-14'},
      ),
    );
    await pumpApp(
      tester,
      size: const Size(390, 2000),
      route: AppRoutes.events,
      overrides: testOverrides(community: community),
    );
    expect(find.text('Stimmt das? · Termin'), findsOneWidget);
    expect(find.text('Flohmarkt Appeldorn'), findsOneWidget);
    await tester.tap(find.text('Stimmt'));
    await tester.pumpAndSettle();
    expect(community.votes, [('r1', true)]);
    expect(find.text('Danke fürs Prüfen.'), findsOneWidget);
  });

  testWidgets('Vereine: a missing club is entered through the form', (
    tester,
  ) async {
    final community = FakeCommunityRepository();
    await pumpApp(
      tester,
      size: const Size(390, 900),
      route: AppRoutes.vereine,
      overrides: testOverrides(community: community, ortsteil: 'grieth'),
    );
    // The town-wide clubs stay visible with an Ortsteil chosen.
    final page = find.descendant(
      of: find.byType(CustomScrollView).hitTestable(),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.textContaining('Für ganz Kalkar'),
      400,
      scrollable: page,
    );
    await tester.scrollUntilVisible(
      find.text('Verein eintragen'),
      400,
      scrollable: page,
    );
    await tester.ensureVisible(find.text('Verein eintragen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verein eintragen'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name des Vereins'),
      'Ruf an 0172 1234567',
    );
    await tester.tap(find.text('Senden'));
    await tester.pumpAndSettle();
    expect(
      find.text('Bitte ohne Telefonnummer, E-Mail oder Link'),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Ruf an 0172 1234567'),
      'Boule-Freunde Grieth',
    );
    await tester.tap(find.text('Art'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sport').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Senden'));
    await tester.pumpAndSettle();
    final (kind, payload) = community.submitted.single;
    expect(kind, ReportKind.verein);
    expect(payload, {
      'name': 'Boule-Freunde Grieth',
      'category': 'Sport',
      'ortsteil': 'grieth',
    });
    expect(
      find.text('Danke. Sobald andere die Meldung bestätigen, erscheint sie.'),
      findsOneWidget,
    );
  });

  testWidgets('the daily limit is said in words', (tester) async {
    await pumpApp(
      tester,
      size: const Size(390, 3000),
      route: AppRoutes.roads,
      overrides: testOverrides(
        community: FakeCommunityRepository(
          submitAnswer: const Err(StatusFailure(429)),
        ),
      ),
    );
    await tester.tap(find.text('Sperrung melden'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Straße oder Ort'),
      'Kesselstraße',
    );
    await tester.tap(find.text('Senden'));
    await tester.pumpAndSettle();
    expect(find.textContaining('genug Meldungen'), findsOneWidget);
  });
}

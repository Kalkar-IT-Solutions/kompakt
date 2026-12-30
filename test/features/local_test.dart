import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/events/events_providers.dart';
import 'package:kalkar_kompakt/features/events/events_repository.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/home/home_tile.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/areas.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

Object? _asset(String name) =>
    jsonDecode(File('assets/seed/$name').readAsStringSync());

void main() {
  group('seed', () {
    test('thirteen Ortsteile, churches, clubs with their own pages', () {
      final info = parseLocalInfo(_asset('ortsteile.json'))!;
      expect(info.ortsteile, hasLength(13));
      expect(info.ortsteile.map((o) => o.name), contains('Wissel'));
      expect(info.churchesIn('wissel').map((c) => c.$1.name), ['St. Clemens']);
      expect(info.vereineIn('grieth'), isNotEmpty);
      expect(info.vereine, everyElement(isA<Object>()));
      expect(info.parishes.where((p) => p.services != null), isNotEmpty);
    });

    test('every event Ortsteil is one of the thirteen or nearby', () {
      final ids = {
        for (final o in parseLocalInfo(_asset('ortsteile.json'))!.ortsteile)
          o.id,
        'umgebung',
      };
      final events = parseEvents(_asset('events.json'))!;
      for (final e in events) {
        expect(ids.containsAll(e.ortsteile), isTrue, reason: e.title);
      }
      expect(events.where((e) => e.ortsteile.contains('grieth')), isNotEmpty);
    });

    test('streets name their Ortsteil, split streets none', () {
      final json = _asset('streets.json')! as Map<String, Object?>;
      final streets = {
        for (final MapEntry(:key, :value)
            in (json['streets']! as Map<String, Object?>).entries)
          key: (value! as List<Object?>).whereType<String>().toList(),
      };
      expect(ortsteilOfStreet(streets, 'Ackerstraße'), 'appeldorn');
      expect(ortsteilOfStreet(streets, 'Gibt es nicht'), isNull);
    });
  });

  group('merging', () {
    final seedConcert = TownEvent(
      title: 'Adventskonzert in der St. Nicolai Kirche',
      kind: EventKind.event,
      start: DateTime(2026, 12, 19, 18),
    );
    final clubConcert = TownEvent(
      title: 'Adventskonzert',
      kind: EventKind.event,
      start: DateTime(2026, 12, 19, 18),
      ortsteile: const ['kalkar'],
    );

    test('the same event from two sources is one', () {
      expect(isSameEvent(seedConcert, clubConcert), isTrue);
      expect(
        isSameEvent(
          seedConcert,
          TownEvent(
            title: 'Adventskonzert',
            kind: EventKind.event,
            start: DateTime(2026, 12, 20),
          ),
        ),
        isFalse,
      );
    });

    test('a club date replaces the seed one, the rest stays', () async {
      final repo = CombinedEventsRepository(
        _List([seedConcert]),
        FakeCouncilRepository(const Err(NetworkFailure())),
        FakeClubEventsRepository(Ok([clubConcert])),
      );
      final events =
          ((await repo.all()) as Ok<List<TownEvent>, FetchFailure>).value;
      expect(events, [clubConcert]);
    });
  });

  group('on screen', () {
    const tall = Size(375, 3000);

    testWidgets('the start page names the Ortsteil and offers the choice', (
      tester,
    ) async {
      await pumpApp(tester, size: tall);
      expect(find.text('Ganz Kalkar'), findsOneWidget);
      await tester.tap(find.text('Ganz Kalkar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grieth'));
      await tester.pumpAndSettle();
      expect(find.text('Grieth'), findsOneWidget);
      expect(find.byType(HomeTile), findsNWidgets(6));
    });

    testWidgets('the events tile prefers the chosen Ortsteil', (tester) async {
      await pumpApp(
        tester,
        size: tall,
        overrides: testOverrides(ortsteil: 'grieth'),
      );
      final tile = tester.widget<HomeTile>(
        find.byWidgetPredicate(
          (w) => w is HomeTile && w.area == AppArea.events,
        ),
      );
      final events = ProviderScope.containerOf(
        tester.element(find.byType(HomeTile).first),
      ).read(upcomingEventsProvider).value!;
      final shown = events.firstWhere((e) => e.title == tile.text);
      expect(shown.ortsteile, contains('grieth'));
    });

    testWidgets('events can be filtered to the Ortsteil', (tester) async {
      await pumpApp(
        tester,
        size: tall,
        route: AppRoutes.events,
        overrides: testOverrides(ortsteil: 'wissel'),
      );
      await tester.tap(
        find.descendant(
          of: find.byType(ChoiceChip),
          matching: find.text('Wissel'),
        ),
      );
      await tester.pumpAndSettle();
      final rows = tester.widgetList<EventRow>(find.byType(EventRow));
      expect(rows, isNotEmpty);
      expect(rows.every((r) => r.event.ortsteile.contains('wissel')), isTrue);
    });

    testWidgets('info shows what is in the Ortsteil', (tester) async {
      await pumpApp(
        tester,
        size: tall,
        route: AppRoutes.info,
        overrides: testOverrides(ortsteil: 'wissel'),
      );
      await unfold(tester, 'Vor Ort');
      expect(find.text('St. Clemens'), findsOneWidget);
      expect(find.textContaining('Gottesdienstzeiten'), findsWidgets);
    });

    testWidgets('without a choice info asks for the Ortsteil', (tester) async {
      await pumpApp(tester, size: tall, route: AppRoutes.info);
      await unfold(tester, 'Vor Ort');
      expect(
        find.text(
          'Mit gewähltem Ortsteil stehen hier Kirchen und Treffpunkte vor '
          'Ort.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a street sets district and Ortsteil at once', (tester) async {
      await pumpApp(tester, size: tall, route: AppRoutes.waste);
      await tester.enterText(find.byType(TextField).first, 'Ackerst');
      await tester.pump();
      expect(find.text('Appeldorn · Bezirk 1'), findsOneWidget);
      await tester.tap(find.text('Ackerstraße'));
      await tester.pumpAndSettle();
      await goTo(tester, AppRoutes.home);
      expect(find.text('Appeldorn'), findsOneWidget);
    });
  });
}

class _List implements EventsRepository {
  new(this.events);

  final List<TownEvent> events;

  @override
  Future<Result<List<TownEvent>, FetchFailure>> all() async => Ok(events);
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/info/parking.dart';
import 'package:kalkar_kompakt/features/info/pharmacies.dart';
import 'package:kalkar_kompakt/features/roads/road_works.dart';
import 'package:kalkar_kompakt/features/transit/departures.dart';
import 'package:kalkar_kompakt/features/transit/timetable.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  group('parsers', () {
    test('roads: works with days, news as links', () {
      final report = parseRoadReport({
        'works': [
          {
            'road': 'Kalkar',
            'title': 'Altkalkarer Straße',
            'kind': 'closure',
            'start': '2026-10-05T00:00:00',
            'end': '2027-03-07T00:00:00',
            'planned': false,
            'blocked': true,
            'distanceKm': 0,
            'url':
                'https://www.kalkar.de/aktuelles/baubeginn-am-altkalkarer-tor',
          },
          {'road': 'A3', 'title': 'broken'},
        ],
        'news': [
          {'title': 'K12', 'date': '2026-10-07', 'url': 'https://kkb.gmbh/x/'},
        ],
      })!;
      expect(report.works, hasLength(1));
      expect(report.works.first.isClosure, isTrue);
      expect(report.works.first.end, const CalendarDate(2027, 3, 7));
      expect(report.news.single.date, const CalendarDate(2026, 10, 7));
      expect(parseRoadReport({'news': <Object?>[]}), isNull);
    });

    test('roads: the stretch from Straßen.NRW comes with the work', () {
      final report = parseRoadReport({
        'works': [
          {
            'road': 'K12',
            'title': 'Wisselerseestr. Kalkar',
            'kind': 'closure',
            'distanceKm': 2,
            'line': [
              [51.75607, 6.3009],
              [51.75157, 6.31332],
              ['kaputt'],
            ],
          },
        ],
        'news': <Object?>[],
      })!;
      expect(report.works.single.line, [
        (lat: 51.75607, lon: 6.3009),
        (lat: 51.75157, lon: 6.31332),
      ]);
    });

    test('departures: delay from real time, notices fall back to vrr.de', () {
      final board = parseStopBoard({
        'departures': [
          {
            'line': '48',
            'destination': 'Kalkar',
            'planned': '2026-10-27T06:37:00',
            'estimated': '2026-10-27T06:40:00',
          },
          {'line': 'BKA1', 'destination': 'Grieth', 'planned': 'kaputt'},
        ],
        'notices': [
          {'title': 'Sperrung der Altkalkarer Straße'},
        ],
      }, testNow)!;
      expect(board.departures.single.delayMinutes, 3);
      expect(board.notices.single.url.host, 'www.vrr.de');
    });

    test('timetable: the bundled plan has every Ortsteil stop', () {
      final plan = parseTimetable(
        jsonDecode(File('assets/seed/timetable.json').readAsStringSync()),
      )!;
      for (final stop in ortsteilStops.values) {
        expect(plan.stops[stop.id], isNotEmpty, reason: stop.name);
      }
      // Monday 26.10. at 19:00 in Grieth: the last 48, then the morning.
      final next = plan.next('de:05154:35929', testNow, count: 2);
      expect(next.first.planned, DateTime(2026, 10, 26, 19, 7));
      expect(next.first.line, '48');
      expect(next.last.planned, DateTime(2026, 10, 27, 6, 37));
    });

    test('timetable: weekdays, added and dropped days, past midnight', () {
      final plan = parseTimetable({
        'validUntil': '2026-11-30',
        'services': {
          'work': {
            'days': '1111100',
            'from': '2026-10-01',
            'to': '2026-11-30',
            'add': ['2026-10-31'],
            'drop': ['2026-10-27'],
          },
        },
        'stops': {
          's': [
            ['07:00', '48', 'Kleve', 'work'],
            ['24:30', 'N', 'Kalkar', 'work'],
            ['kaputt', 'X', 'Y', 'work'],
          ],
        },
      })!;
      // Monday 23:00: Monday's night bus leaves Tuesday 0:30; Tuesday is
      // dropped with its night bus, Wednesday runs.
      final next = plan.next('s', DateTime(2026, 10, 26, 23), count: 3);
      expect(next.map((d) => d.planned), [
        DateTime(2026, 10, 27, 0, 30),
        DateTime(2026, 10, 28, 7),
        DateTime(2026, 10, 29, 0, 30),
      ]);
      // Saturday 31.10. runs as an added day.
      expect(
        plan.next('s', DateTime(2026, 10, 31, 6), count: 1).single.planned,
        DateTime(2026, 10, 31, 7),
      );
      // Nothing after the feed ends (and its last night bus).
      expect(plan.next('s', DateTime(2026, 12, 1, 1)), isEmpty);
    });

    test('parking: the bundled car parks, P numbers in the town centre', () {
      final list = parseParking(
        jsonDecode(File('assets/seed/parking.json').readAsStringSync()),
      );
      expect(list, isNotEmpty);
      final centre = [
        for (final p in list)
          if (p.ortsteil == 'kalkar') p.ref,
      ];
      expect(centre, containsAll(['P2', 'P3', 'P6', 'P9']));
      expect(
        parseParking({
          'parking': [
            {'ortsteil': 'grieth', 'lat': 51.78, 'lon': 6.31, 'spaces': 30},
            {'ortsteil': 'grieth'},
          ],
        }).single.map.queryParameters['mlat'],
        '51.78',
      );
    });

    test('every Ortsteil but Bylerward has a stop', () {
      expect(ortsteilStops, hasLength(12));
      expect(ortsteilStops.containsKey('bylerward'), isFalse);
    });

    test('pharmacies: phone numbers become call links', () {
      final list = parsePharmacies({
        'pharmacies': [
          {
            'name': 'Markt-Apotheke',
            'address': 'Hagsche Straße 100, 47533 Kleve',
            'phone': '02821/18175',
            'day': '2026-10-26',
            'distanceKm': 12,
          },
          {
            'name': 'Adler',
            'address': 'Wesel',
            'phone': '+49 281 24151',
            'day': '2026-10-26',
            'distanceKm': 24,
          },
        ],
      })!;
      expect(list.first.phoneLink, Uri.parse('tel:+49282118175'));
      expect(list.last.phoneLink, Uri.parse('tel:+4928124151'));
    });
  });

  testWidgets('Termine: holidays and school holidays between the dates', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(390, 4000), route: AppRoutes.events);
    // Monday, 26 October: the autumn holidays are running.
    expect(find.text('Herbstferien'), findsOneWidget);
    expect(find.text('Allerheiligen'), findsOneWidget);
    expect(find.byType(CalendarMarkRow), findsWidgets);
  });

  testWidgets('Straßen: the closures in Kalkar first', (tester) async {
    await pumpApp(tester, size: const Size(390, 3000), route: AppRoutes.roads);
    expect(find.text('In Kalkar'), findsOneWidget);
    expect(find.text('Altkalkarer Straße (Altkalkarer Tor)'), findsOneWidget);
    expect(find.text('Gesperrt'), findsOneWidget);
    expect(
      find.text('A3 · Emmerich-Ost - Löwenberger Landwehr'),
      findsOneWidget,
    );
  });

  testWidgets('Straßen: roads without an answer offer a retry', (tester) async {
    await pumpApp(
      tester,
      size: const Size(390, 3000),
      route: AppRoutes.roads,
      overrides: testOverrides(roads: const Err(NetworkFailure())),
    );
    expect(
      find.textContaining('Baustellen gerade nicht abrufbar'),
      findsOneWidget,
    );
  });

  testWidgets('Info: departures at the Ortsteil stop, with the delay', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(390, 4000),
      route: AppRoutes.info,
      overrides: testOverrides(ortsteil: 'grieth'),
    );
    // Not asked before it is opened: the service is not ours.
    expect(find.text('48 → Kalkar Am Bollwerk'), findsNothing);
    await unfold(tester, 'Nächste Busse');
    expect(find.text('48 → Kalkar Am Bollwerk'), findsOneWidget);
    expect(find.textContaining('+3 Min.'), findsOneWidget);
    // The next morning's bus carries its day.
    expect(find.textContaining('Di. 27.10.'), findsWidgets);
  });

  testWidgets('Info: without live data, departures as scheduled', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(390, 4000),
      route: AppRoutes.info,
      overrides: testOverrides(
        ortsteil: 'grieth',
        departures: const Err(NetworkFailure()),
      ),
    );
    await unfold(tester, 'Nächste Busse');
    expect(find.textContaining('Abfahrten nach Fahrplan'), findsOneWidget);
    expect(find.text('48 → Kalkar Am Bollwerk/Schulztr.'), findsWidgets);
    expect(find.textContaining('19:07'), findsOneWidget);
    expect(find.textContaining('ohne Echtzeit'), findsOneWidget);
  });

  testWidgets('Info: parking in the town centre without a choice', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(390, 6000),
      route: AppRoutes.info,
      overrides: testOverrides(),
    );
    await unfold(tester, 'Parken');
    expect(find.text('P3'), findsOneWidget);
    expect(
      find.textContaining('OpenStreetMap-Mitwirkende, ODbL'),
      findsWidgets,
    );
  });

  testWidgets('Info: parking of the chosen Ortsteil', (tester) async {
    await pumpApp(
      tester,
      size: const Size(390, 6000),
      route: AppRoutes.info,
      overrides: testOverrides(ortsteil: 'grieth'),
    );
    await unfold(tester, 'Parken');
    expect(find.text('Rheinwiese'), findsOneWidget);
    expect(find.text('P3'), findsNothing);
  });

  testWidgets('Info: an Ortsteil without parking shows the centre', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(390, 6000),
      route: AppRoutes.info,
      overrides: testOverrides(ortsteil: 'hanselaer'),
    );
    await unfold(tester, 'Parken');
    expect(find.textContaining('In Hanselaer ist kein'), findsOneWidget);
    expect(find.text('P3'), findsOneWidget);
  });

  testWidgets('the start page names the closures in Kalkar', (tester) async {
    await pumpApp(tester, size: const Size(390, 1600));
    expect(find.text('Aktuell 1 Straßensperrung in Kalkar'), findsOneWidget);
    await tester.tap(find.text('Aktuell 1 Straßensperrung in Kalkar'));
    await tester.pumpAndSettle();
    expect(find.text('Altkalkarer Straße (Altkalkarer Tor)'), findsOneWidget);
  });
}

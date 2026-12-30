import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/features/events/events_repository.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/info/info_repository.dart';
import 'package:kalkar_kompakt/features/pollen/pollen_forecast.dart';
import 'package:kalkar_kompakt/features/pollen/pollen_repository.dart';

import '../helpers.dart';

Object? _asset(String name) =>
    jsonDecode(File('assets/seed/$name').readAsStringSync());

void main() {
  group('events', () {
    test('the seed reads, earliest first, with council meetings', () {
      final events = parseEvents(_asset('events.json'))!;
      expect(events, isNotEmpty);
      for (var i = 1; i < events.length; i++) {
        expect(events[i].start.isBefore(events[i - 1].start), isFalse);
      }
      expect(events.where((e) => e.kind == EventKind.council), isNotEmpty);
    });

    test('times are Kalkar wall-clock, offsets dropped', () {
      final events = parseEvents({
        'events': [
          {'title': 'A', 'start': '2026-11-28T11:00:00+01:00'},
          {'title': '', 'start': '2026-11-28'},
          {'title': 'B'},
        ],
      })!;
      expect(events, hasLength(1));
      expect(events.single.start, DateTime(2026, 11, 28, 11));
    });

    test('an exhibition that started earlier is still upcoming', () {
      final exhibition = TownEvent(
        title: 'Ausstellung',
        kind: EventKind.event,
        start: DateTime(2026, 9, 26),
        end: DateTime(2026, 12, 20),
        isAllDay: true,
      );
      expect(exhibition.isUpcomingAt(testNow), isTrue);
      expect(exhibition.isUpcomingAt(DateTime(2026, 12, 21, 8)), isFalse);
    });
  });

  test('info: the seed has its sections and the newest gazette first', () {
    final info = parseTownInfo(_asset('info.json'))!;
    expect(info.sections.map((s) => s.title), contains('Rathaus'));
    expect(info.gazette.first.title, 'Amtsblatt 17/2026');
    expect(info.gazettePage, isNotNull);
    expect(info.links, isNotEmpty);
  });

  group('pollen', () {
    test('reads the recorded DWD file for the Lower Rhine', () {
      final forecast = parseDwdPollen(jsonDecode(fixture('dwd_pollen.json')))!;
      expect(forecast.regionName, 'Rhein.-Westfäl. Tiefland');
      expect(forecast.issuedAt, DateTime(2026, 10, 26, 11));
      expect(forecast.today, hasLength(PollenType.values.length));
    });

    test('noticeable pollen, strongest first', () {
      const forecast = PollenForecast(
        regionName: 'x',
        today: {
          PollenType.hasel: PollenLevel.low,
          PollenType.erle: PollenLevel.medium,
          PollenType.birke: PollenLevel.none,
        },
        tomorrow: {},
      );
      expect(forecast.noticeableToday.map((p) => p.$1), [
        PollenType.erle,
        PollenType.hasel,
      ]);
    });

    test('unknown scale values stay unknown', () {
      expect(PollenLevel.fromDwd('4'), PollenLevel.unknown);
      expect(PollenLevel.fromDwd('-1'), PollenLevel.unknown);
    });
  });
}

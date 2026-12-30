import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/holidays.dart';
import 'package:kalkar_kompakt/core/opening_hours.dart';
import 'package:kalkar_kompakt/features/info/info_repository.dart';

OpeningHours _hours(String title) =>
    parseTownInfo(jsonDecode(File('assets/seed/info.json').readAsStringSync()))!
        .sections
        .firstWhere((s) => s.title == title)
        .hours!;

void main() {
  test('Easter Sunday', () {
    expect(easterSunday(2026), const CalendarDate(2026, 4, 5));
    expect(easterSunday(2027), const CalendarDate(2027, 3, 28));
    expect(easterSunday(2038), const CalendarDate(2038, 4, 25));
  });

  test('NRW holidays include the moveable ones', () {
    final h = nrwHolidays(2027);
    expect(h, contains(const CalendarDate(2027, 3, 26))); // Karfreitag
    expect(h, contains(const CalendarDate(2027, 5, 6))); // Himmelfahrt
    expect(h, contains(const CalendarDate(2027, 5, 27))); // Fronleichnam
    expect(h, hasLength(11));
  });

  group('Rathaus', () {
    final rathaus = _hours('Rathaus');

    test('Monday afternoon is open until 16:00', () {
      final state = rathaus.stateAt(DateTime(2026, 10, 26, 15));
      expect(state, isA<OpenNow>());
      expect((state as OpenNow).until, DateTime(2026, 10, 26, 16));
    });

    test('Monday evening it opens Tuesday at 8:00', () {
      final state = rathaus.stateAt(DateTime(2026, 10, 26, 19));
      expect((state as ClosedNow).opensAt, DateTime(2026, 10, 27, 8));
    });

    test('closed over Easter, open again on Tuesday', () {
      final state = rathaus.stateAt(DateTime(2027, 3, 26, 9)); // Karfreitag
      expect((state as ClosedNow).opensAt, DateTime(2027, 3, 30, 8));
    });
  });

  group('Tourist-Information', () {
    final ti = _hours('Tourist-Information');

    test('winter hours from September, summer hours from April', () {
      expect(
        (ti.stateAt(DateTime(2026, 10, 27, 12)) as OpenNow).until,
        DateTime(2026, 10, 27, 13),
      );
      expect(
        (ti.stateAt(DateTime(2027, 4, 6, 12)) as OpenNow).until,
        DateTime(2027, 4, 6, 13),
      );
      expect(ti.stateAt(DateTime(2026, 10, 27, 10, 30)), isA<ClosedNow>());
    });

    test('shut over Christmas and on Rosenmontag', () {
      final christmas = ti.stateAt(DateTime(2026, 12, 24, 12));
      expect((christmas as ClosedNow).opensAt, DateTime(2026, 12, 27, 11));
      expect(ti.isClosedOn(const CalendarDate(2027, 2, 8)), isTrue);
    });
  });
}

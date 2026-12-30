import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/holidays.dart';
import 'package:kalkar_kompakt/features/events/calendar_marks.dart';

void main() {
  test('holiday names follow the dates', () {
    final h = nrwHolidayDates(2026);
    expect(h[const CalendarDate(2026, 4, 3)], NrwHoliday.karfreitag);
    expect(h[const CalendarDate(2026, 6, 4)], NrwHoliday.fronleichnam);
    expect(h, hasLength(11));
  });

  test('the seed has school holidays for this and the next school year', () {
    final breaks = parseSchoolBreaks(
      jsonDecode(File('assets/seed/ferien.json').readAsStringSync()),
    );
    expect(breaks.map((b) => b.kind).toSet(), SchoolBreak.values.toSet());
    // Through the summer holidays at the end of the school year 2027/28.
    expect(
      breaks.map((b) => b.last.year).reduce(max),
      greaterThanOrEqualTo(2028),
    );
  });

  test('marks between two days: running holidays first, then by date', () {
    const today = CalendarDate(2026, 10, 27);
    final breaks = [
      const SchoolBreakMark(
        SchoolBreak.herbst,
        CalendarDate(2026, 10, 17),
        CalendarDate(2026, 10, 31),
      ),
      const SchoolBreakMark(
        SchoolBreak.weihnacht,
        CalendarDate(2026, 12, 23),
        CalendarDate(2027, 1, 6),
      ),
    ];
    final marks = marksBetween(today, const CalendarDate(2026, 12, 24), breaks);
    expect(marks.first, breaks.first);
    expect(marks.first.shownOn(today), today);
    expect(
      marks,
      contains(
        const HolidayMark(CalendarDate(2026, 11, 1), NrwHoliday.allerheiligen),
      ),
    );
    expect(marks.last, breaks.last);
    // Christmas Day is after the last date shown.
    expect(marks.whereType<HolidayMark>(), hasLength(1));
  });

  test('malformed spans are left out', () {
    expect(
      parseSchoolBreaks({
        'breaks': [
          {'kind': 'herbst', 'first': '2026-10-31', 'last': '2026-10-17'},
          {'kind': 'karneval', 'first': '2027-02-08', 'last': '2027-02-09'},
          {'kind': 'sommer', 'first': '2027-07-19', 'last': '2027-08-31'},
        ],
      }),
      hasLength(1),
    );
  });
}

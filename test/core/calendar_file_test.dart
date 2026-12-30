import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/calendar_file.dart';

CalendarFileEntry _day(
  String title,
  CalendarDate day, {
  CalendarDate? lastDay,
}) => (
  title: title,
  day: day,
  lastDay: lastDay,
  start: null,
  end: null,
  place: null,
  url: null,
  alarmMinutes: null,
);

List<String> _uids(List<CalendarFileEntry> entries) => [
  for (final l in calendarFile(
    entries,
    stamp: DateTime.utc(2026),
  ).split('\r\n'))
    if (l.startsWith('UID:')) l,
];

void main() {
  const first = CalendarDate(2027, 9, 3);

  test('a fair of three days takes three days', () {
    final file = calendarFile([
      _day('Messe', first, lastDay: const CalendarDate(2027, 9, 5)),
    ], stamp: DateTime.utc(2026));
    expect(file, contains('DTSTART;VALUE=DATE:20270903'));
    expect(file, contains('DTEND;VALUE=DATE:20270906'));
  });

  test('a later file names the same entry the same', () {
    final next = _day('Restabfall', const CalendarDate(2026, 12, 28));
    final today = _uids([_day('Bio', const CalendarDate(2026, 12, 23)), next]);
    expect(_uids([next]).single, today.last);
  });

  test('twins in one file stay two entries', () {
    expect(_uids([_day('A', first), _day('A', first)]).toSet(), hasLength(2));
  });
}

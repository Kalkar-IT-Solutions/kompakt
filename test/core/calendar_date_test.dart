import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';

void main() {
  test('reads ISO days and rejects everything else', () {
    expect(
      CalendarDate.tryParse('2026-11-02'),
      const CalendarDate(2026, 11, 2),
    );
    expect(CalendarDate.tryParse('2026-02-30'), isNull);
    expect(CalendarDate.tryParse('2026-11-2'), isNull);
    expect(CalendarDate.tryParse(20261102), isNull);
  });

  test('adds days across months, years and the DST change', () {
    const lastSunday = CalendarDate(2026, 10, 25); // clocks went back
    expect(lastSunday.addDays(1), const CalendarDate(2026, 10, 26));
    expect(lastSunday.addDays(-1), const CalendarDate(2026, 10, 24));
    expect(
      const CalendarDate(2026, 12, 31).addDays(1),
      const CalendarDate(2027, 1, 1),
    );
  });

  test('counts whole days', () {
    const today = CalendarDate(2026, 10, 26);
    expect(const CalendarDate(2026, 11, 2).daysSince(today), 7);
    expect(today.daysSince(today), 0);
    expect(const CalendarDate(2027, 3, 29).daysSince(today), 154);
  });
}

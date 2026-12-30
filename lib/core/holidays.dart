import 'package:kalkar_kompakt/core/calendar_date.dart';

/// The public holidays of North Rhine-Westphalia; their names come from
/// the ARB (`holidayName`) under [name].
enum NrwHoliday {
  neujahr,
  karfreitag,
  ostermontag,
  tagDerArbeit,
  himmelfahrt,
  pfingstmontag,
  fronleichnam,
  einheit,
  allerheiligen,
  weihnachten1,
  weihnachten2,
}

/// Easter Sunday in the Gregorian calendar (anonymous algorithm).
CalendarDate easterSunday(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = ((h + l - 7 * m + 114) % 31) + 1;
  return CalendarDate(year, month, day);
}

/// The public holidays of North Rhine-Westphalia in [year], by date.
Map<CalendarDate, NrwHoliday> nrwHolidayDates(int year) {
  final easter = easterSunday(year);
  return {
    CalendarDate(year, 1, 1): NrwHoliday.neujahr,
    easter.addDays(-2): NrwHoliday.karfreitag,
    easter.addDays(1): NrwHoliday.ostermontag,
    CalendarDate(year, 5, 1): NrwHoliday.tagDerArbeit,
    easter.addDays(39): NrwHoliday.himmelfahrt,
    easter.addDays(50): NrwHoliday.pfingstmontag,
    easter.addDays(60): NrwHoliday.fronleichnam,
    CalendarDate(year, 10, 3): NrwHoliday.einheit,
    CalendarDate(year, 11, 1): NrwHoliday.allerheiligen,
    CalendarDate(year, 12, 25): NrwHoliday.weihnachten1,
    CalendarDate(year, 12, 26): NrwHoliday.weihnachten2,
  };
}

/// The public holidays of North Rhine-Westphalia in [year].
Set<CalendarDate> nrwHolidays(int year) => nrwHolidayDates(year).keys.toSet();

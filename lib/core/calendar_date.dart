import 'package:flutter/foundation.dart';

/// A day in the calendar of Kalkar, without time or zone: a collection or
/// an all-day event happens on this day wherever the phone is.
@immutable
class CalendarDate implements Comparable<CalendarDate> {
  const new(this.year, this.month, this.day);

  /// The local day of [instant].
  factory of(DateTime instant) {
    final local = instant.toLocal();
    return CalendarDate(local.year, local.month, local.day);
  }

  /// Reads `YYYY-MM-DD`; null for anything else.
  static CalendarDate? tryParse(Object? value) {
    if (value is! String || value.length != 10) return null;
    final parts = value.split('-').map(int.tryParse).toList();
    if (parts case [final int y, final int m, final int d]) {
      final date = CalendarDate(y, m, d);
      // Rejects 2026-02-30 and the like.
      final check = date.atLocal();
      return check.month == m && check.day == d ? date : null;
    }
    return null;
  }

  final int year;
  final int month;
  final int day;

  /// Midnight of this day in local time, or [hour]:[minute].
  DateTime atLocal([int hour = 0, int minute = 0]) =>
      DateTime(year, month, day, hour, minute);

  /// The day [days] later (earlier when negative).
  CalendarDate addDays(int days) =>
      CalendarDate.of(DateTime(year, month, day + days, 12));

  /// Whole days from [other] to this day.
  int daysSince(CalendarDate other) => DateTime.utc(
    year,
    month,
    day,
  ).difference(DateTime.utc(other.year, other.month, other.day)).inDays;

  bool isBefore(CalendarDate other) => compareTo(other) < 0;

  @override
  int compareTo(CalendarDate other) =>
      (year - other.year) * 10000 +
      (month - other.month) * 100 +
      (day - other.day);

  @override
  bool operator ==(Object other) =>
      other is CalendarDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  /// `2026-10-26`
  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';
}

import 'package:flutter/foundation.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/holidays.dart';

/// One recurring opening: on [weekdays] (1 = Monday) of [months] (empty:
/// all year) from [fromMinute] to [toMinute] after midnight.
@immutable
class OpeningSlot {
  const new({
    required this.weekdays,
    required this.fromMinute,
    required this.toMinute,
    this.months = const {},
  });

  final Set<int> weekdays;
  final Set<int> months;
  final int fromMinute;
  final int toMinute;

  bool appliesTo(CalendarDate day) =>
      weekdays.contains(day.atLocal().weekday) &&
      (months.isEmpty || months.contains(day.month));

  @override
  bool operator ==(Object other) =>
      other is OpeningSlot &&
      setEquals(other.weekdays, weekdays) &&
      setEquals(other.months, months) &&
      other.fromMinute == fromMinute &&
      other.toMinute == toMinute;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(weekdays),
    Object.hashAllUnordered(months),
    fromMinute,
    toMinute,
  );
}

/// Whether a place is open, at a given moment.
sealed class OpenState {
  const new();
}

/// Open now, until [until].
final class OpenNow extends OpenState {
  const new(this.until);

  final DateTime until;
}

/// Closed now; opens again at [opensAt], null when not within two weeks.
final class ClosedNow extends OpenState {
  const new(this.opensAt);

  final DateTime? opensAt;
}

/// The opening hours of a place in Kalkar, with the days it stays shut.
@immutable
class OpeningHours {
  const new({
    required this.slots,
    this.closedOnHolidays = false,
    this.closedDates = const {},
    this.closedOnRosenmontag = false,
  });

  final List<OpeningSlot> slots;

  /// Shut on the public holidays of North Rhine-Westphalia.
  final bool closedOnHolidays;

  /// Shut every year on these `(month, day)`.
  final Set<(int, int)> closedDates;
  final bool closedOnRosenmontag;

  bool isClosedOn(CalendarDate day) =>
      closedDates.contains((day.month, day.day)) ||
      (closedOnHolidays && nrwHolidays(day.year).contains(day)) ||
      (closedOnRosenmontag && easterSunday(day.year).addDays(-48) == day);

  /// The state at [now]. Pure.
  OpenState stateAt(DateTime now) {
    final today = CalendarDate.of(now);
    final minute = now.hour * 60 + now.minute;
    if (!isClosedOn(today)) {
      for (final s in slots) {
        if (s.appliesTo(today) &&
            s.fromMinute <= minute &&
            minute < s.toMinute) {
          return OpenNow(today.atLocal().add(Duration(minutes: s.toMinute)));
        }
      }
    }
    for (var offset = 0; offset < 14; offset++) {
      final day = today.addDays(offset);
      if (isClosedOn(day)) continue;
      final starts = [
        for (final s in slots)
          if (s.appliesTo(day) && (offset > 0 || s.fromMinute > minute))
            s.fromMinute,
      ]..sort();
      if (starts.isNotEmpty) {
        return ClosedNow(day.atLocal().add(Duration(minutes: starts.first)));
      }
    }
    return const ClosedNow(null);
  }
}

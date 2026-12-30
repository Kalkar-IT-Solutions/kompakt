import 'package:flutter/foundation.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';

enum EventKind {
  /// A public event: market, festival, concert.
  event,

  /// A meeting of the council or one of its committees.
  council,
}

/// One date in Kalkar's calendar.
@immutable
class TownEvent {
  const new({
    required this.title,
    required this.kind,
    required this.start,
    this.end,
    this.isAllDay = false,
    this.place,
    this.url,
    this.ortsteile = const [],
    this.reportId,
  });

  final String title;
  final EventKind kind;

  /// Local wall-clock time in Kalkar; midnight for all-day events.
  final DateTime start;
  final DateTime? end;
  final bool isAllDay;
  final String? place;
  final Uri? url;

  /// The Ortsteile it belongs to (ids); empty when the whole town or not
  /// known, `umgebung` for places just outside (Schloss Moyland).
  final List<String> ortsteile;

  /// The id of the report it came from; null when a source has it.
  final String? reportId;

  /// Reported by users and confirmed by others, not from a source.
  bool get isReported => reportId != null;

  CalendarDate get day => CalendarDate.of(start);

  /// Whether it is still on at [now]: not yet over, or (all day) today.
  bool isUpcomingAt(DateTime now) {
    final last = end ?? start;
    return isAllDay
        ? !CalendarDate.of(last).isBefore(CalendarDate.of(now))
        : last.isAfter(now) ||
              (end == null && CalendarDate.of(start) == CalendarDate.of(now));
  }

  @override
  bool operator ==(Object other) =>
      other is TownEvent &&
      other.title == title &&
      other.kind == kind &&
      other.start == start &&
      other.end == end &&
      other.isAllDay == isAllDay &&
      other.place == place &&
      other.url == url &&
      listEquals(other.ortsteile, ortsteile) &&
      other.reportId == reportId;

  @override
  int get hashCode => Object.hash(
    title,
    kind,
    start,
    end,
    isAllDay,
    place,
    url,
    Object.hashAll(ortsteile),
    reportId,
  );
}

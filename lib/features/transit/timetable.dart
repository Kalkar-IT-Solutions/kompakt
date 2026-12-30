import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';
import 'package:kalkar_kompakt/features/transit/departures.dart';

/// The days a timetable service runs: weekdays between [from] and [to],
/// plus [added], minus [dropped] (GTFS calendar and calendar_dates).
@immutable
class ServiceDays {
  const new({
    required this.weekdays,
    required this.from,
    required this.to,
    this.added = const {},
    this.dropped = const {},
  });

  /// Monday first, as in GTFS.
  final List<bool> weekdays;
  final CalendarDate from;
  final CalendarDate to;
  final Set<CalendarDate> added;
  final Set<CalendarDate> dropped;

  bool runsOn(CalendarDate day) {
    if (dropped.contains(day)) return false;
    if (added.contains(day)) return true;
    return !day.isBefore(from) &&
        !to.isBefore(day) &&
        weekdays[day.atLocal().weekday - 1];
  }
}

/// One planned departure: minutes after midnight of the service day (past
/// 24:00 for a late bus that belongs to the day before).
typedef PlannedTrip = ({
  int minutes,
  String line,
  String destination,
  String service,
});

/// VRR's planned timetable for the Ortsteil stops, bundled with the app
/// (`assets/seed/timetable.json`, built by `tool/seed/build_timetable.py`).
@immutable
class Timetable {
  const new({
    required this.validUntil,
    required this.services,
    required this.stops,
  });

  /// The last day the feed covers; after it the plan says nothing.
  final CalendarDate validUntil;
  final Map<String, ServiceDays> services;

  /// Stop id → trips, sorted by time.
  final Map<String, List<PlannedTrip>> stops;

  /// The next [count] departures at [stopId] from [now] on, looking at
  /// most two days ahead.
  List<Departure> next(String stopId, DateTime now, {int count = 8}) {
    final trips = stops[stopId] ?? const [];
    final today = CalendarDate.of(now);
    // A set: two services may run the same bus on one day.
    final found = <Departure>{};
    // Yesterday too: its trips past 24:00 run tonight.
    for (var offset = -1; offset <= 2 && found.length < count; offset++) {
      final day = today.addDays(offset);
      if (validUntil.isBefore(day)) break;
      for (final t in trips) {
        final at = day.atLocal(0, t.minutes);
        if (at.isBefore(now)) continue;
        if (services[t.service]?.runsOn(day) != true) continue;
        found.add(
          Departure(line: t.line, destination: t.destination, planned: at),
        );
      }
    }
    final sorted = found.toList()
      ..sort((a, b) => a.planned.compareTo(b.planned));
    return List.unmodifiable(sorted.take(count));
  }
}

/// Reads the bundled timetable; null when it is not one.
Timetable? parseTimetable(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final until = CalendarDate.tryParse(json['validUntil']);
  final services = json['services'];
  final stops = json['stops'];
  if (until == null ||
      services is! Map<String, Object?> ||
      stops is! Map<String, Object?>) {
    return null;
  }
  Set<CalendarDate> days(Object? list) => {
    if (list is List<Object?>)
      for (final d in list)
        if (CalendarDate.tryParse(d) case final CalendarDate day) day,
  };
  return Timetable(
    validUntil: until,
    services: {
      for (final MapEntry(:key, :value) in services.entries)
        if (value
            case {
              'days': final String w,
              'from': final Object from,
              'to': final Object to,
            }
            when w.length == 7)
          if ((CalendarDate.tryParse(from), CalendarDate.tryParse(to)) case (
            final CalendarDate from,
            final CalendarDate to,
          ))
            key: ServiceDays(
              weekdays: [for (final c in w.split('')) c == '1'],
              from: from,
              to: to,
              added: days(value['add']),
              dropped: days(value['drop']),
            ),
    },
    stops: {
      for (final MapEntry(:key, :value) in stops.entries)
        if (value is List<Object?>)
          key: [
            for (final t in value)
              if (t case [
                final String time,
                final String line,
                final String destination,
                final String service,
              ])
                if (_minutes(time) case final int minutes)
                  (
                    minutes: minutes,
                    line: line,
                    destination: destination,
                    service: service,
                  ),
          ],
    },
  );
}

/// `25:42` → 1542; null when it is not a time.
int? _minutes(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length != 2) return null;
  final (h, m) = (int.tryParse(parts[0]), int.tryParse(parts[1]));
  if (h == null || m == null || m >= 60) return null;
  return h * 60 + m;
}

/// The bundled timetable; an `AsyncError` carries the [FetchFailure].
final timetableProvider = FutureProvider<Timetable>((ref) async {
  final bundle = ref.watch(assetBundleProvider);
  return switch (await loadSeedJson(bundle, 'assets/seed/timetable.json')) {
    Ok(:final value) => switch (parseTimetable(value)) {
      final Timetable t => t,
      null => throw const FormatFailure(),
    },
    Err(:final failure) => throw failure,
  };
});

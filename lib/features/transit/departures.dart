import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/kalkar_api.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/transit/timetable.dart';

/// A bus stop the app shows departures for.
@immutable
class BusStop {
  const new(this.id, this.name);

  /// The global stop id (`de:05154:35649`).
  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is BusStop && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// One central stop per Ortsteil (VRR, checked 27.10.2026); Bylerward has
/// none of its own. The backend passes on only these.
const ortsteilStops = <String, BusStop>{
  'kalkar': BusStop('de:05154:35649', 'Markt'),
  'altkalkar': BusStop('de:05154:35646', 'Altkalkarer Straße'),
  'appeldorn': BusStop('de:05154:35662', 'Appeldorn Markt'),
  'emmericher-eyland': BusStop('de:05154:35916', 'Köstershof'),
  'grieth': BusStop('de:05154:35929', 'Grieth'),
  'hanselaer': BusStop('de:05154:35643', 'Hanselaer'),
  'hoennepel': BusStop('de:05154:35645', 'Hönnepel'),
  'kehrum': BusStop('de:05154:35650', 'Kehrum'),
  'neulouisendorf': BusStop('de:05154:35927', 'Hochstraße'),
  'niedermoermter': BusStop('de:05154:35653', 'Niedermörmter Kirche'),
  'wissel': BusStop('de:05154:35920', 'Wissel Grundschule'),
  'wisselward': BusStop('de:05154:35918', 'Lockenhof'),
};

/// A stop the buses skip for a while, and where they stop instead. The
/// VRR timetable does not know (its own notice says so), so it is kept
/// here by hand, with its source.
@immutable
class StopClosure {
  const new({
    required this.replacement,
    required this.until,
    required this.reason,
  });

  final BusStop replacement;

  /// The last day it is closed, as announced.
  final CalendarDate until;
  final String reason;
}

/// Bahnhofstraße, at JYSK: the stop instead of Markt and Altkalkarer
/// Straße while the Altkalkarer Straße is closed.
const fachmarktzentrum = BusStop('de:05154:37332', 'Fachmarktzentrum');

/// Closed stops (VRR notice "Sperrung der Altkalkarer Straße in Kalkar",
/// 05.10.2026 until about 29.01.2027).
const stopClosures = <String, StopClosure>{
  'de:05154:35649': StopClosure(
    replacement: fachmarktzentrum,
    until: CalendarDate(2027, 1, 29),
    reason: 'Sperrung der Altkalkarer Straße',
  ),
  'de:05154:35646': StopClosure(
    replacement: fachmarktzentrum,
    until: CalendarDate(2027, 1, 29),
    reason: 'Sperrung der Altkalkarer Straße',
  ),
};

/// The closure of [stop] on [today]; null when the buses stop there.
StopClosure? closureOf(BusStop stop, CalendarDate today) {
  final c = stopClosures[stop.id];
  return c == null || c.until.isBefore(today) ? null : c;
}

/// Where the buses actually stop instead of [stop] on [today].
BusStop servedStop(BusStop stop, CalendarDate today) =>
    closureOf(stop, today)?.replacement ?? stop;

/// A bus leaving the stop. Times are Kalkar's wall clock.
@immutable
class Departure {
  const new({
    required this.line,
    required this.destination,
    required this.planned,
    this.estimated,
    this.isCancelled = false,
  });

  final String line;
  final String destination;
  final DateTime planned;

  /// With real-time data only.
  final DateTime? estimated;
  final bool isCancelled;

  /// Minutes late (negative: early); null without real-time data.
  int? get delayMinutes => estimated?.difference(planned).inMinutes;

  @override
  bool operator ==(Object other) =>
      other is Departure &&
      other.line == line &&
      other.destination == destination &&
      other.planned == planned &&
      other.estimated == estimated &&
      other.isCancelled == isCancelled;

  @override
  int get hashCode =>
      Object.hash(line, destination, planned, estimated, isCancelled);
}

/// The next departures of a stop and the association's notices for it
/// (closures, moved stops), as of [fetchedAt].
@immutable
class StopBoard {
  const new({
    required this.departures,
    required this.notices,
    required this.fetchedAt,
    this.isPlanOnly = false,
  });

  final List<Departure> departures;

  /// From the bundled timetable because the live data could not be read:
  /// no delays, no cancellations, no notices.
  final bool isPlanOnly;

  /// Titles with a link to the VRR notice, when there is one.
  final List<InfoLink> notices;
  final DateTime fetchedAt;
}

/// Reads the backend's `/departures/<stop>.json`; null when it is not one.
StopBoard? parseStopBoard(Object? json, DateTime fetchedAt) {
  if (json is! Map<String, Object?>) return null;
  final list = json['departures'];
  if (list is! List<Object?>) return null;
  final notices = json['notices'];
  return StopBoard(
    fetchedAt: fetchedAt,
    departures: List.unmodifiable([
      for (final d in list.whereType<Map<String, Object?>>())
        if ((d['line'], d['destination'], jsonInstant(d['planned'])) case (
          final String line,
          final String destination,
          final DateTime planned,
        ))
          Departure(
            line: line,
            destination: destination,
            planned: planned,
            estimated: jsonInstant(d['estimated']),
            isCancelled: d['cancelled'] == true,
          ),
    ]),
    notices: List.unmodifiable([
      if (notices is List<Object?>)
        for (final n in notices.whereType<Map<String, Object?>>())
          if (n['title'] case final String title)
            InfoLink(
              title: title,
              url: switch (n['url']) {
                final String url when url.startsWith('https://') => Uri.parse(
                  url,
                ),
                _ => Uri.https('www.vrr.de'),
              },
            ),
    ]),
  );
}

abstract interface class DeparturesRepository {
  Future<Result<StopBoard, FetchFailure>> next(BusStop stop);
}

/// VRR's timetable information, asked live by the backend.
final class ApiDeparturesRepository implements DeparturesRepository {
  new(this._client, this._now);

  final http.Client _client;
  final DateTime Function() _now;

  @override
  Future<Result<StopBoard, FetchFailure>> next(BusStop stop) async =>
      switch (await fetchJson(
        _client,
        kalkarApi('/departures/${stop.id}.json'),
      )) {
        Ok(:final value) => switch (parseStopBoard(value, _now())) {
          final StopBoard board => Ok(board),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

final departuresRepositoryProvider = Provider<DeparturesRepository>(
  (ref) => ApiDeparturesRepository(
    ref.watch(httpClientProvider),
    ref.watch(clockProvider).now,
  ),
);

/// The stop of the chosen Ortsteil; null without a choice or for an
/// Ortsteil without its own stop.
final busStopProvider = Provider<BusStop?>(
  (ref) => ortsteilStops[ref.watch(selectedOrtsteilProvider).value],
);

/// The board of the chosen Ortsteil's stop (or of its replacement while
/// it is closed); asked when the page shows it, dropped when it does not.
/// Without live data it falls back to the bundled timetable. Null without
/// a stop; an `AsyncError` carries the live `FetchFailure` when the
/// timetable has nothing either.
final FutureProvider<StopBoard?> stopBoardProvider =
    FutureProvider.autoDispose<StopBoard?>((ref) async {
      final stop = ref.watch(busStopProvider);
      if (stop == null) return null;
      final now = ref.watch(clockProvider).now();
      final served = servedStop(stop, CalendarDate.of(now));
      final result = await ref.watch(departuresRepositoryProvider).next(served);
      switch (result) {
        case Ok(:final value):
          return value;
        case Err(:final failure):
          final Timetable plan;
          try {
            plan = await ref.watch(timetableProvider.future);
          } on FetchFailure {
            throw failure;
          }
          final planned = plan.next(served.id, now);
          if (planned.isEmpty) throw failure;
          return StopBoard(
            departures: planned,
            notices: const [],
            fetchedAt: now,
            isPlanOnly: true,
          );
      }
    });

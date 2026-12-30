import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/kalkar_api.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';

/// Events and council meetings in Kalkar.
abstract interface class EventsRepository {
  /// All known dates, earliest first.
  Future<Result<List<TownEvent>, FetchFailure>> all();
}

/// The dates bundled with the app.
final class SeedEventsRepository implements EventsRepository {
  new(this._bundle);

  static const path = 'assets/seed/events.json';

  final AssetBundle _bundle;

  @override
  Future<Result<List<TownEvent>, FetchFailure>> all() async =>
      switch (await loadSeedJson(_bundle, path)) {
        Ok(:final value) => switch (parseEvents(value)) {
          final List<TownEvent> events => Ok(events),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

/// Reads the seed format, earliest first; null when it is not one. Entries
/// without title or start are skipped.
List<TownEvent>? parseEvents(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final list = json['events'];
  if (list is! List<Object?>) return null;
  final events =
      list.whereType<Map<String, Object?>>().map(_event).nonNulls.toList()
        ..sort((a, b) => a.start.compareTo(b.start));
  return List.unmodifiable(events);
}

TownEvent? _event(Map<String, Object?> e) {
  final (title, start) = (e['title'], _local(e['start']));
  if (title is! String || title.isEmpty || start == null) return null;
  final place = e['place'];
  final url = e['url'];
  return TownEvent(
    title: title,
    kind: e['kind'] == 'council' ? EventKind.council : EventKind.event,
    start: start,
    end: _local(e['end']),
    isAllDay: e['allDay'] == true,
    place: place is String && place.isNotEmpty ? place : null,
    url: url is String ? Uri.tryParse(url) : null,
    ortsteile: switch (e['ortsteile']) {
      final List<Object?> ids => List.unmodifiable(ids.whereType<String>()),
      _ => const [],
    },
  );
}

/// Reads `2026-11-28T11:00` or `2026-11-28` as Kalkar's wall-clock time.
/// An offset in the string is dropped on purpose: the seed lists local
/// times, and a phone abroad should still read the time on the poster.
DateTime? _local(Object? value) {
  if (value is! String) return null;
  final wall = RegExp(r'^\d{4}-\d{2}-\d{2}(T\d{2}:\d{2}(:\d{2})?)?')
      .stringMatch(value);
  return wall == null ? null : DateTime.tryParse(wall);
}

/// Upcoming council meetings.
abstract interface class CouncilRepository {
  Future<Result<List<TownEvent>, FetchFailure>> upcoming();
}

/// The council portal's iCal feed, turned into JSON by the backend.
final class ApiCouncilRepository implements CouncilRepository {
  new(this._client);

  final http.Client _client;

  @override
  Future<Result<List<TownEvent>, FetchFailure>> upcoming() async =>
      switch (await fetchJson(_client, kalkarApi('/council.json'))) {
        Ok(:final value) => switch (parseEvents(value)) {
          final List<TownEvent> events => Ok(events),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

/// Events from the clubs' own calendars (Grieth, Musikverein, Schützen
/// Hönnepel), read by the backend.
abstract interface class ClubEventsRepository {
  Future<Result<List<TownEvent>, FetchFailure>> upcoming();
}

final class ApiClubEventsRepository implements ClubEventsRepository {
  new(this._client);

  final http.Client _client;

  @override
  Future<Result<List<TownEvent>, FetchFailure>> upcoming() async =>
      switch (await fetchJson(_client, kalkarApi('/club-events.json'))) {
        Ok(:final value) => switch (parseEvents(value)) {
          final List<TownEvent> events => Ok(events),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

/// Whether [a] and [b] are the same event from two sources: the same day
/// and a longer word in common (`Adventskonzert`, `Weihnachtslieder`).
bool isSameEvent(TownEvent a, TownEvent b) {
  if (a.day != b.day) return false;
  Set<String> words(String title) => {
    for (final m in RegExp('[A-Za-zÄÖÜäöüß]{7,}').allMatches(title))
      (m[0] ?? '').toLowerCase(),
  };
  return a.title.toLowerCase() == b.title.toLowerCase() ||
      words(a.title).intersection(words(b.title)).isNotEmpty;
}

/// The seed's events with the council meetings from the portal and the
/// clubs' calendars. A live date replaces the same one from the seed; when
/// a source does not answer, the seed's own dates stay, so the page is
/// never emptier than the bundled data.
final class CombinedEventsRepository implements EventsRepository {
  new(this._seed, this._council, [this._clubs]);

  final EventsRepository _seed;
  final CouncilRepository _council;
  final ClubEventsRepository? _clubs;

  @override
  Future<Result<List<TownEvent>, FetchFailure>> all() async {
    final seed = await _seed.all();
    if (seed case Err(:final failure)) return Err(failure);
    final seeded = switch (seed) {
      Ok(:final value) => value,
      Err() => const <TownEvent>[],
    };
    final withCouncil = switch (await _council.upcoming()) {
      Ok(value: final council) => [
        ...seeded.where((e) => e.kind != EventKind.council),
        ...council,
      ],
      Err() => [...seeded],
    };
    final clubs = switch (await _clubs?.upcoming()) {
      Ok(:final value) => value,
      _ => const <TownEvent>[],
    };
    final events = [
      for (final e in withCouncil)
        if (!clubs.any((c) => isSameEvent(c, e))) e,
      ...clubs,
    ]..sort((a, b) => a.start.compareTo(b.start));
    return Ok(List.unmodifiable(events));
  }
}

final councilRepositoryProvider = Provider<CouncilRepository>(
  (ref) => ApiCouncilRepository(ref.watch(httpClientProvider)),
);

final clubEventsRepositoryProvider = Provider<ClubEventsRepository>(
  (ref) => ApiClubEventsRepository(ref.watch(httpClientProvider)),
);

final eventsRepositoryProvider = Provider<EventsRepository>(
  (ref) => CombinedEventsRepository(
    SeedEventsRepository(ref.watch(assetBundleProvider)),
    ref.watch(councilRepositoryProvider),
    ref.watch(clubEventsRepositoryProvider),
  ),
);

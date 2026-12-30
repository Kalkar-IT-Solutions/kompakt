import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/kalkar_api.dart';
import 'package:kalkar_kompakt/core/opening_hours.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';

abstract interface class InfoRepository {
  Future<Result<TownInfo, FetchFailure>> load();
}

/// The facts bundled with the app, with their sources in the file.
final class SeedInfoRepository implements InfoRepository {
  new(this._bundle);

  static const path = 'assets/seed/info.json';

  final AssetBundle _bundle;

  @override
  Future<Result<TownInfo, FetchFailure>> load() async =>
      switch (await loadSeedJson(_bundle, path)) {
        Ok(:final value) => switch (parseTownInfo(value)) {
          final TownInfo info => Ok(info),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

/// Reads the seed format; null when it is not one.
TownInfo? parseTownInfo(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final asOf = CalendarDate.tryParse(json['asOf']);
  if (asOf == null) return null;
  final gazette = json['gazette'];
  final gazetteMap = gazette is Map<String, Object?>
      ? gazette
      : const <String, Object?>{};
  final issues = _maps(gazetteMap['issues']).map(_link).nonNulls.toList()
    ..sort((a, b) => (b.date ?? asOf).compareTo(a.date ?? asOf));
  return TownInfo(
    asOf: asOf,
    sections: List.unmodifiable(_maps(json['sections']).map(_section).nonNulls),
    gazette: List.unmodifiable(issues),
    gazettePage: _uri(gazetteMap['url']),
    links: List.unmodifiable(_maps(json['links']).map(_link).nonNulls),
  );
}

Iterable<Map<String, Object?>> _maps(Object? v) =>
    v is List<Object?> ? v.whereType<Map<String, Object?>>() : const [];

String? _text(Object? v) => v is String && v.isNotEmpty ? v : null;

Uri? _uri(Object? v) => v is String && v.isNotEmpty ? Uri.tryParse(v) : null;

InfoSection? _section(Map<String, Object?> s) {
  final title = s['title'];
  if (title is! String) return null;
  final facts = [
    for (final f in _maps(s['facts']))
      if ((f['term'], f['value']) case (final String t, final String v))
        Fact(
          term: t,
          value: v,
          termEn: _text(f['term_en']),
          valueEn: _text(f['value_en']),
          link: _uri(f['link']),
        ),
  ];
  return facts.isEmpty
      ? null
      : InfoSection(
          title: title,
          titleEn: _text(s['title_en']),
          facts: List.unmodifiable(facts),
          hours: parseOpeningHours(s['hours']),
          isPinned: s['pinned'] == true,
        );
}

/// Reads the seed's `hours` (slots, closed days); null when it has none.
OpeningHours? parseOpeningHours(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final slots = [
    for (final slot in _maps(json['slots']))
      if ((_ints(slot['days']), _minute(slot['from']), _minute(slot['to']))
          case (final days, final int from, final int to) when days.isNotEmpty)
        OpeningSlot(
          weekdays: days,
          months: _ints(slot['months']),
          fromMinute: from,
          toMinute: to,
        ),
  ];
  if (slots.isEmpty) return null;
  final closed = json['closedDates'];
  return OpeningHours(
    slots: List.unmodifiable(slots),
    closedOnHolidays: json['closedOnHolidays'] == true,
    closedOnRosenmontag: json['closedOnRosenmontag'] == true,
    closedDates: {
      if (closed is List<Object?>)
        for (final d in closed.whereType<String>())
          if (d.split('-').map(int.tryParse).toList() case [
            final int month,
            final int day,
          ])
            (month, day),
    },
  );
}

Set<int> _ints(Object? v) =>
    v is List<Object?> ? v.whereType<int>().toSet() : const {};

/// `08:30` → 510.
int? _minute(Object? v) {
  if (v is! String) return null;
  if (v.split(':').map(int.tryParse).toList() case [final int h, final int m]) {
    return h * 60 + m;
  }
  return null;
}

InfoLink? _link(Map<String, Object?> l) =>
    switch ((l['title'], _uri(l['url']))) {
      (final String title, final Uri url) => InfoLink(
        title: title,
        titleEn: _text(l['title_en']),
        url: url,
        date: CalendarDate.tryParse(l['date']),
      ),
      _ => null,
    };

final infoRepositoryProvider = Provider<InfoRepository>(
  (ref) => SeedInfoRepository(ref.watch(assetBundleProvider)),
);

/// The issues of the Amtsblatt, newest first.
abstract interface class GazetteRepository {
  Future<Result<List<InfoLink>, FetchFailure>> issues();
}

/// The list on abi.kalkar.de, turned into JSON by the backend.
final class ApiGazetteRepository implements GazetteRepository {
  new(this._client);

  final http.Client _client;

  @override
  Future<Result<List<InfoLink>, FetchFailure>> issues() async =>
      switch (await fetchJson(_client, kalkarApi('/gazette.json'))) {
        Ok(value: {'issues': final List<Object?> list}) => Ok(
          List.unmodifiable([
            for (final issue in list.whereType<Map<String, Object?>>())
              if (_link(issue) case final InfoLink link)
                InfoLink(
                  title: gazetteTitle(link.title),
                  url: link.url,
                  date: link.date,
                ),
          ]),
        ),
        Ok() => const Err(FormatFailure()),
        Err(:final failure) => Err(failure),
      };
}

/// `Amtsblatt, 17. Ausgabe 2026` → `Amtsblatt 17/2026`, as the town cites
/// it; anything else stays as it is.
String gazetteTitle(String title) {
  final match = RegExp(r'^Amtsblatt, (\d+)\. Ausgabe (\d{4})$')
      .firstMatch(title);
  return match == null
      ? title
      : 'Amtsblatt ${match.group(1)}/${match.group(2)}';
}

final gazetteRepositoryProvider = Provider<GazetteRepository>(
  (ref) => ApiGazetteRepository(ref.watch(httpClientProvider)),
);

/// The town's facts, with the Amtsblatt issues from abi.kalkar.de when it
/// answers (otherwise the seed's); an `AsyncError` with a `FetchFailure`
/// when the seed cannot be read.
final townInfoProvider = FutureProvider<TownInfo>((ref) async {
  final result = await ref.watch(infoRepositoryProvider).load();
  final seed = switch (result) {
    Ok(:final value) => value,
    Err(:final failure) => throw failure,
  };
  final live = await ref.watch(gazetteRepositoryProvider).issues();
  return switch (live) {
    Ok(:final value) when value.isNotEmpty => TownInfo(
      asOf: seed.asOf,
      sections: seed.sections,
      gazette: value,
      gazettePage: seed.gazettePage,
      links: seed.links,
    ),
    _ => seed,
  };
});

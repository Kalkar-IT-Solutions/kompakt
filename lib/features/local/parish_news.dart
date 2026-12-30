import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/kalkar_api.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';

/// What the Catholic parishes publish: their newest items and the current
/// weekly bulletin "Gemeinde aktuell".
@immutable
class ParishNews {
  const new({required this.news, this.bulletin});

  /// Newest first; title, day and page only.
  final List<InfoLink> news;

  /// The current bulletin (PDF) with its date.
  final InfoLink? bulletin;
}

abstract interface class ParishNewsRepository {
  Future<Result<ParishNews, FetchFailure>> current();
}

/// katholisch-kalkar.de, read by the backend (RSS and homepage).
final class ApiParishNewsRepository implements ParishNewsRepository {
  new(this._client);

  final http.Client _client;

  @override
  Future<Result<ParishNews, FetchFailure>> current() async =>
      switch (await fetchJson(_client, kalkarApi('/parish-news.json'))) {
        Ok(:final value) => switch (parseParishNews(value)) {
          final ParishNews news => Ok(news),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

/// Reads the backend's answer; null when it is not one.
ParishNews? parseParishNews(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final news = json['news'];
  if (news is! List<Object?>) return null;
  InfoLink? link(Map<String, Object?> m, String title) =>
      switch ((m['url'], CalendarDate.tryParse(m['date']))) {
        (final String url, final CalendarDate date) => InfoLink(
          title: title,
          url: Uri.parse(url),
          date: date,
        ),
        _ => null,
      };
  return ParishNews(
    news: List.unmodifiable([
      for (final item in news.whereType<Map<String, Object?>>())
        if (item['title'] case final String title) ?link(item, title),
    ]),
    bulletin: switch (json['bulletin']) {
      final Map<String, Object?> b => link(b, 'Gemeinde aktuell'),
      _ => null,
    },
  );
}

final parishNewsRepositoryProvider = Provider<ParishNewsRepository>(
  (ref) => ApiParishNewsRepository(ref.watch(httpClientProvider)),
);

/// The parishes' news; null while loading or when the backend does not
/// answer (the section then stays away).
final parishNewsProvider = FutureProvider<ParishNews?>((ref) async {
  final result = await ref.watch(parishNewsRepositoryProvider).current();
  return switch (result) {
    Ok(:final value) => value,
    Err() => null,
  };
});

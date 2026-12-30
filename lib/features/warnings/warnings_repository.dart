import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/kalkar_api.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/warnings/warning.dart';

/// Active public warnings for the district of Kleve.
abstract interface class WarningsRepository {
  /// The warnings, most severe first.
  Future<Result<List<Warning>, FetchFailure>> current();
}

/// The NINA dashboard of the BBK for the district of Kleve (ARS
/// 051540000000; Kalkar is 05154024), through the backend: NINA sends no
/// CORS header and an incomplete certificate chain.
final class NinaWarningsRepository implements WarningsRepository {
  new(this._client);

  static final Uri _uri = kalkarApi('/nina/dashboard/051540000000.json');

  final http.Client _client;

  @override
  Future<Result<List<Warning>, FetchFailure>> current() async =>
      switch (await fetchJson(_client, _uri)) {
        Ok(:final value) => switch (parseNinaDashboard(value)) {
          final List<Warning> warnings => Ok(warnings),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

/// Reads a NINA dashboard answer, most severe first; null when it is not a
/// list. Entries without a headline are skipped.
List<Warning>? parseNinaDashboard(Object? json) {
  if (json is! List<Object?>) return null;
  final warnings =
      json.whereType<Map<String, Object?>>().map(_parseItem).nonNulls.toList()
        ..sort((a, b) => a.severity.index.compareTo(b.severity.index));
  return List.unmodifiable(warnings);
}

Warning? _parseItem(Map<String, Object?> item) {
  final payload = item['payload'];
  final data = payload is Map<String, Object?> ? payload['data'] : null;
  final fields = data is Map<String, Object?>
      ? data
      : const <String, Object?>{};
  final title = item['i18nTitle'];
  final headline =
      (title is Map<String, Object?> ? title['de'] : null) ??
      fields['headline'];
  final id = item['id'];
  if (headline is! String || headline.isEmpty || id is! String) return null;
  final provider = fields['provider'];
  return Warning(
    id: id,
    headline: headline,
    severity: WarningSeverity.fromCap(fields['severity'] ?? item['severity']),
    provider: provider is String ? provider : '',
    headlines: {
      if (title is Map<String, Object?>)
        for (final MapEntry(:key, :value) in title.entries)
          if (value is String && value.isNotEmpty) key: value,
    },
    sentAt: jsonInstant(item['sent'] ?? item['startDate']),
  );
}

final warningsRepositoryProvider = Provider<WarningsRepository>(
  (ref) => NinaWarningsRepository(ref.watch(httpClientProvider)),
);

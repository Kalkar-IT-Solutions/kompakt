import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/kalkar_api.dart';
import 'package:kalkar_kompakt/core/reading.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/pollen/pollen_forecast.dart';

/// The pollen forecast for Kalkar.
abstract interface class PollenRepository {
  Future<Result<PollenForecast, FetchFailure>> current();
}

/// The DWD's pollen index (open data, no key), through the backend: the
/// DWD sends no CORS header.
final class DwdPollenRepository implements PollenRepository {
  new(this._client);

  static final Uri _uri = kalkarApi('/dwd/pollen.json');

  final http.Client _client;

  @override
  Future<Result<PollenForecast, FetchFailure>> current() async =>
      switch (await fetchJson(_client, _uri)) {
        Ok(:final value) => switch (parseDwdPollen(value)) {
          final PollenForecast forecast => Ok(forecast),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

/// Kalkar lies in the Rhenish-Westphalian lowland: NRW (40), part 41. The
/// file maps no districts; this is a geographic choice.
const int kalkarPollenPartRegion = 41;

/// Reads the DWD file for [kalkarPollenPartRegion]; null when it is not
/// one or lacks the region.
PollenForecast? parseDwdPollen(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final content = json['content'];
  if (content is! List<Object?>) return null;
  final region = content
      .whereType<Map<String, Object?>>()
      .where((c) => c['partregion_id'] == kalkarPollenPartRegion)
      .firstOrNull;
  final pollen = region?['Pollen'];
  if (region == null || pollen is! Map<String, Object?>) return null;
  Map<PollenType, PollenLevel> day(String key) => {
    for (final type in PollenType.values)
      type: switch (pollen[type.dwdKey]) {
        final Map<String, Object?> levels => PollenLevel.fromDwd(levels[key]),
        _ => PollenLevel.unknown,
      },
  };
  final name = region['partregion_name'];
  return PollenForecast(
    regionName: name is String ? name : '',
    issuedAt: _dwdTime(json['last_update']),
    today: day('today'),
    tomorrow: day('tomorrow'),
  );
}

/// `2026-10-26 11:00 Uhr` → local time.
DateTime? _dwdTime(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value.replaceAll(' Uhr', '').replaceFirst(' ', 'T'));
}

final pollenRepositoryProvider = Provider<PollenRepository>(
  (ref) => DwdPollenRepository(ref.watch(httpClientProvider)),
);

class PollenNotifier extends ReadingNotifier<PollenForecast> {
  @override
  Future<Result<PollenForecast, FetchFailure>> fetch() =>
      ref.read(pollenRepositoryProvider).current();
}

final pollenProvider =
    AsyncNotifierProvider<PollenNotifier, Reading<PollenForecast>>(
      PollenNotifier.new,
    );

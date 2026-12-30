import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/water_level/gauge_reading.dart';

/// The current Rhine levels at the gauges around Kalkar.
abstract interface class WaterLevelRepository {
  /// One reading per [GaugeStation], in that order.
  Future<Result<List<GaugeReading>, FetchFailure>> current();
}

/// PEGELONLINE of the WSV, no key, CORS open.
final class PegelOnlineWaterLevelRepository implements WaterLevelRepository {
  new(this._client);

  final http.Client _client;

  static Uri _uri(GaugeStation station) => Uri.https(
    'www.pegelonline.wsv.de',
    '/webservices/rest-api/v2/stations/${station.pegelOnlineName}.json',
    {'includeTimeseries': 'true', 'includeCurrentMeasurement': 'true'},
  );

  @override
  Future<Result<List<GaugeReading>, FetchFailure>> current() async {
    final answers = await Future.wait(
      GaugeStation.values.map((s) => fetchJson(_client, _uri(s))),
    );
    final readings = <GaugeReading>[];
    for (final (i, answer) in answers.indexed) {
      switch (answer) {
        case Err(:final failure):
          return Err(failure);
        case Ok(:final value):
          final reading = parsePegelOnlineStation(
            GaugeStation.values[i],
            value,
          );
          if (reading == null) return const Err(FormatFailure());
          readings.add(reading);
      }
    }
    return Ok(List.unmodifiable(readings));
  }
}

/// Reads a PEGELONLINE station with its `W` time series and current
/// measurement; null when it is not one.
GaugeReading? parsePegelOnlineStation(GaugeStation station, Object? json) {
  if (json is! Map<String, Object?>) return null;
  final series = json['timeseries'];
  if (series is! List<Object?>) return null;
  final water = series
      .whereType<Map<String, Object?>>()
      .where((t) => t['shortname'] == 'W')
      .firstOrNull;
  final measurement = water?['currentMeasurement'];
  if (measurement is! Map<String, Object?>) return null;
  final value = jsonDouble(measurement['value']);
  final measuredAt = jsonInstant(measurement['timestamp']);
  if (value == null || measuredAt == null) return null;
  return GaugeReading(
    station: station,
    levelCm: value,
    measuredAt: measuredAt,
    level: GaugeLevel.fromPegelOnline(
      measurement['stateMnwMhw'],
      measurement['stateNswHsw'],
    ),
    riverKm: jsonDouble(json['km']),
  );
}

final waterLevelRepositoryProvider = Provider<WaterLevelRepository>(
  (ref) => PegelOnlineWaterLevelRepository(ref.watch(httpClientProvider)),
);

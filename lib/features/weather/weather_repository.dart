import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/weather/weather.dart';

/// The current weather at Kalkar.
abstract interface class WeatherRepository {
  Future<Result<Weather, FetchFailure>> current();
}

/// Bright Sky (DWD open data), no key, CORS open.
final class BrightSkyWeatherRepository implements WeatherRepository {
  new(this._client);

  final http.Client _client;

  static final Uri _uri = Uri.https('api.brightsky.dev', '/current_weather', {
    'lat': '51.7389',
    'lon': '6.2925',
  });

  @override
  Future<Result<Weather, FetchFailure>> current() async =>
      switch (await fetchJson(_client, _uri)) {
        Ok(:final value) => switch (parseBrightSkyCurrent(value)) {
          final Weather weather => Ok(weather),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

/// Reads a Bright Sky `current_weather` answer; null when it is not one.
Weather? parseBrightSkyCurrent(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final weather = json['weather'];
  if (weather is! Map<String, Object?>) return null;
  final observedAt = jsonInstant(weather['timestamp']);
  if (observedAt == null) return null;
  return Weather(
    observedAt: observedAt,
    condition: WeatherCondition.fromBrightSky(weather['icon']),
    stationName: _stationName(json['sources'], weather['source_id']),
    temperatureCelsius: jsonDouble(weather['temperature']),
    windSpeedKmh: jsonDouble(weather['wind_speed_10']),
    windGustKmh: jsonDouble(weather['wind_gust_speed_10']),
    windDirectionDegrees: jsonDouble(weather['wind_direction_10']),
    precipitationLastHourMm: jsonDouble(weather['precipitation_60']),
    relativeHumidityPercent: jsonDouble(weather['relative_humidity']),
  );
}

String _stationName(Object? sources, Object? sourceId) {
  if (sources is! List<Object?>) return '';
  final named = sources.whereType<Map<String, Object?>>();
  final main = named.where((s) => s['id'] == sourceId).firstOrNull;
  final name = (main ?? named.firstOrNull)?['station_name'];
  return name is String ? _titleCase(name) : '';
}

String _titleCase(String name) => name
    .split(' ')
    .map(
      (w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1).toLowerCase(),
    )
    .join(' ');

final weatherRepositoryProvider = Provider<WeatherRepository>(
  (ref) => BrightSkyWeatherRepository(ref.watch(httpClientProvider)),
);

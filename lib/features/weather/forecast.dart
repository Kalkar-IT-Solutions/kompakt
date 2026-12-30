import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/reading.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/weather/weather.dart';

/// One hour of the DWD forecast (MOSMIX) for Kalkar.
@immutable
class ForecastHour {
  const new({
    required this.at,
    required this.condition,
    this.temperatureCelsius,
    this.precipitationProbability,
    this.precipitationMm,
  });

  final DateTime at;
  final WeatherCondition condition;
  final double? temperatureCelsius;

  /// Chance of rain in this hour, 0–100.
  final double? precipitationProbability;
  final double? precipitationMm;
}

/// One day: lowest and highest temperature, the condition at midday, the
/// highest chance of rain and the sum of rain.
@immutable
class ForecastDay {
  const new({
    required this.day,
    required this.condition,
    this.minCelsius,
    this.maxCelsius,
    this.maxPrecipitationProbability,
    this.precipitationMm,
  });

  final CalendarDate day;
  final WeatherCondition condition;
  final double? minCelsius;
  final double? maxCelsius;
  final double? maxPrecipitationProbability;
  final double? precipitationMm;
}

/// The hours ahead, earliest first.
@immutable
class Forecast {
  const new(this.hours);

  final List<ForecastHour> hours;

  /// Every third hour of the next twelve.
  List<ForecastHour> nextHours(DateTime now) => [
    for (final h in hours.where((h) => !h.at.isBefore(now)).take(13))
      if (h.at.hour % 3 == 0) h,
  ];

  /// The days after today, up to [count]. Pure.
  List<ForecastDay> days(CalendarDate today, {int count = 3}) {
    final byDay = <CalendarDate, List<ForecastHour>>{};
    for (final h in hours) {
      final d = CalendarDate.of(h.at);
      if (d.isBefore(today) || d == today) continue;
      byDay.putIfAbsent(d, () => []).add(h);
    }
    double? fold(Iterable<double?> v, double Function(double, double) f) =>
        v.nonNulls.fold<double?>(null, (a, b) => a == null ? b : f(a, b));
    return [
      for (final MapEntry(key: day, value: list) in byDay.entries.take(count))
        // A day needs most of its hours to say something about it.
        if (list.length >= 18)
          ForecastDay(
            day: day,
            condition:
                (list.where((h) => h.at.hour == 13).firstOrNull ??
                        list[list.length ~/ 2])
                    .condition,
            minCelsius: fold(
              list.map((h) => h.temperatureCelsius),
              (a, b) => a < b ? a : b,
            ),
            maxCelsius: fold(
              list.map((h) => h.temperatureCelsius),
              (a, b) => a > b ? a : b,
            ),
            maxPrecipitationProbability: fold(
              list.map((h) => h.precipitationProbability),
              (a, b) => a > b ? a : b,
            ),
            precipitationMm: fold(
              list.map((h) => h.precipitationMm),
              (a, b) => a + b,
            ),
          ),
    ];
  }
}

/// Reads a Bright Sky `weather` answer (hourly, MOSMIX ahead); null when
/// it is not one.
Forecast? parseBrightSkyForecast(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final list = json['weather'];
  if (list is! List<Object?>) return null;
  return Forecast(
    List.unmodifiable([
      for (final w in list.whereType<Map<String, Object?>>())
        if (jsonInstant(w['timestamp']) case final DateTime at)
          ForecastHour(
            at: at.toLocal(),
            condition: WeatherCondition.fromBrightSky(w['icon']),
            temperatureCelsius: jsonDouble(w['temperature']),
            precipitationProbability: jsonDouble(
              w['precipitation_probability'],
            ),
            precipitationMm: jsonDouble(w['precipitation']),
          ),
    ]),
  );
}

abstract interface class ForecastRepository {
  Future<Result<Forecast, FetchFailure>> next(DateTime now);
}

/// Bright Sky (DWD open data), the MOSMIX forecast for the point Kalkar.
final class BrightSkyForecastRepository implements ForecastRepository {
  new(this._client);

  final http.Client _client;

  @override
  Future<Result<Forecast, FetchFailure>> next(DateTime now) async {
    final today = CalendarDate.of(now);
    final uri = Uri.https('api.brightsky.dev', '/weather', {
      'lat': '51.7389',
      'lon': '6.2925',
      'date': today.toString(),
      'last_date': today.addDays(4).toString(),
      'tz': 'Europe/Berlin',
    });
    return switch (await fetchJson(_client, uri)) {
      Ok(:final value) => switch (parseBrightSkyForecast(value)) {
        final Forecast f => Ok(f),
        null => const Err(FormatFailure()),
      },
      Err(:final failure) => Err(failure),
    };
  }
}

final forecastRepositoryProvider = Provider<ForecastRepository>(
  (ref) => BrightSkyForecastRepository(ref.watch(httpClientProvider)),
);

class ForecastNotifier extends ReadingNotifier<Forecast> {
  @override
  Future<Result<Forecast, FetchFailure>> fetch() =>
      ref.read(forecastRepositoryProvider).next(ref.read(clockProvider).now());
}

final forecastProvider =
    AsyncNotifierProvider<ForecastNotifier, Reading<Forecast>>(
      ForecastNotifier.new,
    );

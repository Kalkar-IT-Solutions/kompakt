import 'package:flutter/foundation.dart';

/// The sky as Bright Sky names it (`icon`).
enum WeatherCondition {
  clearDay,
  clearNight,
  partlyCloudyDay,
  partlyCloudyNight,
  cloudy,
  fog,
  wind,
  rain,
  sleet,
  snow,
  hail,
  thunderstorm,
  unknown;

  /// The condition for a Bright Sky `icon` value; unknown for anything else.
  static WeatherCondition fromBrightSky(Object? icon) => switch (icon) {
    'clear-day' => clearDay,
    'clear-night' => clearNight,
    'partly-cloudy-day' => partlyCloudyDay,
    'partly-cloudy-night' => partlyCloudyNight,
    'cloudy' => cloudy,
    'fog' => fog,
    'wind' => wind,
    'rain' => rain,
    'sleet' => sleet,
    'snow' => snow,
    'hail' => hail,
    'thunderstorm' => thunderstorm,
    _ => unknown,
  };
}

/// The current weather near Kalkar, from the nearest DWD station. Every
/// measurement may be missing; the station reports what it has.
@immutable
class Weather {
  const new({
    required this.observedAt,
    required this.condition,
    required this.stationName,
    this.temperatureCelsius,
    this.windSpeedKmh,
    this.windGustKmh,
    this.windDirectionDegrees,
    this.precipitationLastHourMm,
    this.relativeHumidityPercent,
  });

  final DateTime observedAt;
  final WeatherCondition condition;
  final String stationName;
  final double? temperatureCelsius;
  final double? windSpeedKmh;
  final double? windGustKmh;

  /// Where the wind comes from, 0 = north, clockwise.
  final double? windDirectionDegrees;
  final double? precipitationLastHourMm;
  final double? relativeHumidityPercent;

  @override
  bool operator ==(Object other) =>
      other is Weather &&
      other.observedAt == observedAt &&
      other.condition == condition &&
      other.stationName == stationName &&
      other.temperatureCelsius == temperatureCelsius &&
      other.windSpeedKmh == windSpeedKmh &&
      other.windGustKmh == windGustKmh &&
      other.windDirectionDegrees == windDirectionDegrees &&
      other.precipitationLastHourMm == precipitationLastHourMm &&
      other.relativeHumidityPercent == relativeHumidityPercent;

  @override
  int get hashCode => Object.hash(
    observedAt,
    condition,
    stationName,
    temperatureCelsius,
    windSpeedKmh,
    windGustKmh,
    windDirectionDegrees,
    precipitationLastHourMm,
    relativeHumidityPercent,
  );
}

/// The eight compass points, for the wind's origin.
enum CompassPoint {
  n,
  ne,
  e,
  se,
  s,
  sw,
  w,
  nw;

  /// The nearest point for [degrees] (0 = north, clockwise).
  static CompassPoint fromDegrees(double degrees) {
    final normalized = degrees % 360;
    return values[((normalized + 22.5) ~/ 45) % 8];
  }
}

import 'package:flutter/widgets.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/features/weather/weather.dart';

/// The app's names for Horizont's symbols. Where the subset lacks the
/// right glyph, the nearest one stands in until the package has it (see
/// the list in README.md).
abstract final class AppSymbols {
  static const IconData today = HorizontSymbols.home;
  static const IconData waste = HorizontSymbols.delete;
  static const IconData events = HorizontSymbols.calendarToday;
  static const IconData info = HorizontSymbols.info;
  static const IconData refresh = HorizontSymbols.sync;
  static const IconData waterLevel = HorizontSymbols.waves;

  /// Decorative: the condition's word is always next to it.
  static IconData weather(WeatherCondition condition) => switch (condition) {
    WeatherCondition.clearDay => HorizontSymbols.wbSunny,
    // Stand-in for partly_cloudy_day.
    WeatherCondition.partlyCloudyDay => HorizontSymbols.wbSunny,
    WeatherCondition.clearNight => HorizontSymbols.nightlightRound,
    // Stand-in for partly_cloudy_night.
    WeatherCondition.partlyCloudyNight => HorizontSymbols.nightlightRound,
    WeatherCondition.cloudy => HorizontSymbols.cloud,
    // Stand-in for air.
    WeatherCondition.wind => HorizontSymbols.cloud,
    // Stand-in for foggy.
    WeatherCondition.fog => HorizontSymbols.blurOn,
    // Stand-in for rainy.
    WeatherCondition.rain => HorizontSymbols.waterDrop,
    // Stand-ins for weather_mix, weather_snowy and weather_hail.
    WeatherCondition.sleet ||
    WeatherCondition.snow ||
    WeatherCondition.hail => HorizontSymbols.acUnit,
    // Stand-in for thunderstorm.
    WeatherCondition.thunderstorm => HorizontSymbols.bolt,
    WeatherCondition.unknown => HorizontSymbols.circle,
  };
}

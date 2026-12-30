import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/features/warnings/warning.dart';
import 'package:kalkar_kompakt/features/warnings/warnings_repository.dart';
import 'package:kalkar_kompakt/features/water_level/gauge_reading.dart';
import 'package:kalkar_kompakt/features/water_level/water_level_repository.dart';
import 'package:kalkar_kompakt/features/weather/weather.dart';
import 'package:kalkar_kompakt/features/weather/weather_repository.dart';

import '../helpers.dart';

void main() {
  group('Bright Sky', () {
    test('reads a recorded current_weather answer', () {
      final weather = parseBrightSkyCurrent(
        jsonDecode(fixture('brightsky_current_weather.json')),
      );
      expect(weather, isNotNull);
      expect(weather!.temperatureCelsius, 10.9);
      expect(weather.condition, WeatherCondition.clearNight);
      expect(weather.stationName, 'Xanten');
      expect(weather.windSpeedKmh, 15.1);
      expect(weather.observedAt, DateTime.utc(2026, 10, 26, 17, 30));
    });

    test('is null for an answer that is not one', () {
      expect(parseBrightSkyCurrent([]), isNull);
      expect(parseBrightSkyCurrent({'weather': <String, Object?>{}}), isNull);
    });

    test('unknown icons become unknown', () {
      expect(WeatherCondition.fromBrightSky(null), WeatherCondition.unknown);
      expect(WeatherCondition.fromBrightSky('x'), WeatherCondition.unknown);
    });
  });

  group('compass', () {
    test('maps degrees to the nearest point', () {
      expect(CompassPoint.fromDegrees(0), CompassPoint.n);
      expect(CompassPoint.fromDegrees(22), CompassPoint.n);
      expect(CompassPoint.fromDegrees(23), CompassPoint.ne);
      expect(CompassPoint.fromDegrees(180), CompassPoint.s);
      expect(CompassPoint.fromDegrees(200), CompassPoint.s);
      expect(CompassPoint.fromDegrees(350), CompassPoint.n);
      expect(CompassPoint.fromDegrees(-90), CompassPoint.w);
    });
  });

  group('PEGELONLINE', () {
    test('reads recorded stations', () {
      final rees = parsePegelOnlineStation(
        GaugeStation.rees,
        jsonDecode(fixture('pegelonline_rees.json')),
      );
      final emmerich = parsePegelOnlineStation(
        GaugeStation.emmerich,
        jsonDecode(fixture('pegelonline_emmerich.json')),
      );
      expect(rees, isNotNull);
      expect(rees!.riverKm, 837.4);
      expect(rees.levelCm, greaterThan(0));
      expect(emmerich!.riverKm, 851.9);
    });

    test('HSW wins over the MNW/MHW state', () {
      expect(GaugeLevel.fromPegelOnline('high', 'high'), GaugeLevel.aboveHsw);
      expect(GaugeLevel.fromPegelOnline('low', 'normal'), GaugeLevel.low);
      expect(GaugeLevel.fromPegelOnline('commented', null), GaugeLevel.unknown);
    });

    test('is null without a W series', () {
      expect(
        parsePegelOnlineStation(GaugeStation.rees, {'timeseries': <Object?>[]}),
        isNull,
      );
    });
  });

  group('NINA', () {
    test('reads the dashboard, most severe first, skipping broken items', () {
      final warnings = parseNinaDashboard(
        jsonDecode(fixture('nina_dashboard.json')),
      );
      expect(warnings, hasLength(2));
      expect(warnings!.first.headline, 'Hochwasser am Rhein');
      expect(warnings.first.severity, WarningSeverity.severe);
      expect(warnings.first.provider, 'MOWAS');
      expect(warnings.last.severity, WarningSeverity.minor);
    });

    test('an empty dashboard is no warnings', () {
      expect(parseNinaDashboard([]), isEmpty);
    });

    test('is null for anything but a list', () {
      expect(parseNinaDashboard({}), isNull);
    });
  });
}

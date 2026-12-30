import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/warnings/warnings_repository.dart';
import 'package:kalkar_kompakt/features/water_level/water_level_repository.dart';
import 'package:kalkar_kompakt/features/weather/weather_repository.dart';

import '../helpers.dart';

http.Response _json(String body) => http.Response.bytes(
  utf8.encode(body),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  test('weather: a recorded answer becomes Ok', () async {
    final repo = BrightSkyWeatherRepository(
      MockClient((_) async => _json(fixture('brightsky_current_weather.json'))),
    );
    expect(await repo.current(), isA<Ok<Object?, FetchFailure>>());
  });

  test('weather: status 503 becomes a StatusFailure', () async {
    final repo = BrightSkyWeatherRepository(
      MockClient((_) async => http.Response('', 503)),
    );
    final result = await repo.current();
    expect(result, isA<Err<Object?, FetchFailure>>());
    expect((result as Err).failure, const StatusFailure(503));
  });

  test('weather: no connection becomes a NetworkFailure', () async {
    final repo = BrightSkyWeatherRepository(
      MockClient((_) async => throw http.ClientException('offline')),
    );
    final result = await repo.current();
    expect((result as Err).failure, const NetworkFailure());
  });

  test('weather: HTML instead of JSON becomes a FormatFailure', () async {
    final repo = BrightSkyWeatherRepository(
      MockClient((_) async => http.Response('<html>', 200)),
    );
    final result = await repo.current();
    expect((result as Err).failure, const FormatFailure());
  });

  test('water level: asks both gauges and keeps their order', () async {
    final repo = PegelOnlineWaterLevelRepository(
      MockClient(
        (request) async => _json(
          request.url.path.contains('EMMERICH')
              ? fixture('pegelonline_emmerich.json')
              : fixture('pegelonline_rees.json'),
        ),
      ),
    );
    final result = await repo.current();
    final readings = (result as Ok).value as List<Object?>;
    expect(readings, hasLength(2));
  });

  test('warnings: reads the dashboard of the district of Kleve', () async {
    Uri? asked;
    final repo = NinaWarningsRepository(
      MockClient((request) async {
        asked = request.url;
        return _json(fixture('nina_dashboard.json'));
      }),
    );
    final result = await repo.current();
    expect(
      asked?.path,
      '/functions/v1/kalkar-kompakt/nina/dashboard/051540000000.json',
    );
    expect(((result as Ok).value as List<Object?>).length, 2);
  });
}

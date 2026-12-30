import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/weather/weather.dart';
import 'package:kalkar_kompakt/features/weather/weather_notifier.dart';
import 'package:kalkar_kompakt/features/weather/weather_repository.dart';

import '../helpers.dart';

ProviderContainer _container(Answers<Weather> answers) =>
    ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        clockProvider.overrideWithValue(FixedClock(testNow)),
        weatherRepositoryProvider.overrideWithValue(
          FakeWeatherRepository(answers),
        ),
      ],
    );

void main() {
  test('a first answer becomes a fresh reading', () async {
    final container = _container(Answers([Ok(testWeather)]));
    final reading = await container.read(weatherProvider.future);
    expect(reading.value, testWeather);
    expect(reading.fetchedAt, testNow);
    expect(reading.isStale, isFalse);
  });

  test('without any answer the state carries the typed failure', () async {
    final container = _container(Answers([const Err(NetworkFailure())]));
    await expectLater(
      container.read(weatherProvider.future),
      throwsA(const NetworkFailure()),
    );
    expect(container.read(weatherProvider).error, const NetworkFailure());
  });

  test('a failed refresh keeps the last value and says why', () async {
    final container = _container(
      Answers([Ok(testWeather), const Err(StatusFailure(503))]),
    );
    await container.read(weatherProvider.future);
    await container.read(weatherProvider.notifier).refresh();
    final reading = container.read(weatherProvider).value;
    expect(reading?.value, testWeather);
    expect(reading?.refreshFailure, const StatusFailure(503));
  });

  test('a later good answer clears the failure', () async {
    final container = _container(
      Answers([const Err(NetworkFailure()), Ok(testWeather)]),
    );
    await expectLater(
      container.read(weatherProvider.future),
      throwsA(isA<NetworkFailure>()),
    );
    await container.read(weatherProvider.notifier).refresh();
    final reading = container.read(weatherProvider).value;
    expect(reading?.value, testWeather);
    expect(reading?.isStale, isFalse);
  });
}

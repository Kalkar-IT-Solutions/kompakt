import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/reading.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/weather/weather.dart';
import 'package:kalkar_kompakt/features/weather/weather_repository.dart';

class WeatherNotifier extends ReadingNotifier<Weather> {
  @override
  Future<Result<Weather, FetchFailure>> fetch() =>
      ref.read(weatherRepositoryProvider).current();
}

final weatherProvider =
    AsyncNotifierProvider<WeatherNotifier, Reading<Weather>>(
      WeatherNotifier.new,
    );

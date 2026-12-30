import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/reading.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/water_level/gauge_reading.dart';
import 'package:kalkar_kompakt/features/water_level/water_level_repository.dart';

class WaterLevelNotifier extends ReadingNotifier<List<GaugeReading>> {
  @override
  Future<Result<List<GaugeReading>, FetchFailure>> fetch() =>
      ref.read(waterLevelRepositoryProvider).current();
}

final waterLevelProvider =
    AsyncNotifierProvider<WaterLevelNotifier, Reading<List<GaugeReading>>>(
      WaterLevelNotifier.new,
    );

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/reading.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/warnings/warning.dart';
import 'package:kalkar_kompakt/features/warnings/warnings_repository.dart';

class WarningsNotifier extends ReadingNotifier<List<Warning>> {
  @override
  Future<Result<List<Warning>, FetchFailure>> fetch() =>
      ref.read(warningsRepositoryProvider).current();
}

final warningsProvider =
    AsyncNotifierProvider<WarningsNotifier, Reading<List<Warning>>>(
      WarningsNotifier.new,
    );

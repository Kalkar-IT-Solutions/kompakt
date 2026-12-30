import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';

/// The last good answer of a source and, when the latest refresh failed,
/// why. A failed refresh keeps the old value on screen with its time
/// instead of blanking the section.
@immutable
class Reading<T> {
  const new({
    required this.value,
    required this.fetchedAt,
    this.refreshFailure,
  });

  final T value;

  /// When [value] arrived.
  final DateTime fetchedAt;

  /// Why the latest refresh failed; null when [value] is current.
  final FetchFailure? refreshFailure;

  /// Whether [value] is older than the latest attempt.
  bool get isStale => refreshFailure != null;

  Reading<T> withRefreshFailure(FetchFailure failure) =>
      Reading(value: value, fetchedAt: fetchedAt, refreshFailure: failure);

  @override
  bool operator ==(Object other) =>
      other is Reading<T> &&
      other.value == value &&
      other.fetchedAt == fetchedAt &&
      other.refreshFailure == refreshFailure;

  @override
  int get hashCode => Object.hash(value, fetchedAt, refreshFailure);
}

/// The view model of one public source: loads on first watch, keeps the
/// last good [Reading] across failed refreshes. Without any good answer the
/// state is an `AsyncError` carrying the [FetchFailure].
abstract class ReadingNotifier<T> extends AsyncNotifier<Reading<T>> {
  /// Asks the source once.
  Future<Result<T, FetchFailure>> fetch();

  @override
  Future<Reading<T>> build() async {
    final result = await fetch();
    return switch (result) {
      Ok(:final value) => _fresh(value),
      Err(:final failure) => throw failure,
    };
  }

  /// Asks the source again; on failure the last good value stays.
  Future<void> refresh() async {
    final previous = state.value;
    final result = await fetch();
    if (!ref.mounted) return;
    state = switch (result) {
      Ok(:final value) => AsyncData(_fresh(value)),
      Err(:final failure) when previous != null => AsyncData(
        previous.withRefreshFailure(failure),
      ),
      Err(:final failure) => AsyncError(failure, StackTrace.current),
    };
  }

  Reading<T> _fresh(T value) =>
      Reading(value: value, fetchedAt: ref.read(clockProvider).now());
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The source of "now". Domain and view code read time only from here, so
/// tests run on a fixed clock.
abstract interface class Clock {
  DateTime now();
}

/// The wall clock of the device.
final class SystemClock implements Clock {
  const new();

  @override
  DateTime now() => DateTime.now();
}

/// A clock that always says [instant]; for tests and goldens.
final class FixedClock implements Clock {
  const new(this.instant);

  final DateTime instant;

  @override
  DateTime now() => instant;
}

final clockProvider = Provider<Clock>((ref) => const SystemClock());

import 'package:flutter/painting.dart';

/// Colours the map owns, outside Horizont's accent and states, the way a
/// chart owns its series: they name a kind of place on the map, and the
/// pin's sign says it too.
abstract final class MapColors {
  /// The German bus stop sign (Zeichen 224): a yellow H on green, the same
  /// in light and dark, as on the street.
  static const Color stopSign = Color(0xFF2E7D4F);

  /// The H on [stopSign].
  static const Color stopLetter = Color(0xFFF5D547);
}

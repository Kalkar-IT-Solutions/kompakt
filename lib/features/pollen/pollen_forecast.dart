import 'package:flutter/foundation.dart';

/// The eight pollen the DWD forecasts, by its keys.
enum PollenType {
  hasel('Hasel'),
  erle('Erle'),
  esche('Esche'),
  birke('Birke'),
  graeser('Graeser'),
  roggen('Roggen'),
  beifuss('Beifuss'),
  ambrosia('Ambrosia');

  new(this.dwdKey);

  final String dwdKey;
}

/// The DWD's scale from none to high, with its half steps.
enum PollenLevel {
  none,
  noneToLow,
  low,
  lowToMedium,
  medium,
  mediumToHigh,
  high,
  unknown;

  static PollenLevel fromDwd(Object? value) => switch (value) {
    '0' => none,
    '0-1' => noneToLow,
    '1' => low,
    '1-2' => lowToMedium,
    '2' => medium,
    '2-3' => mediumToHigh,
    '3' => high,
    _ => unknown,
  };

  /// Whether there is any pollen to speak of.
  bool get isNoticeable => this != none && this != unknown;
}

/// The pollen forecast for the Lower Rhine (DWD part region 41,
/// Rhein.-Westfäl. Tiefland).
@immutable
class PollenForecast {
  const new({
    required this.regionName,
    required this.today,
    required this.tomorrow,
    this.issuedAt,
  });

  final String regionName;

  /// Local time in Germany, as the DWD writes it.
  final DateTime? issuedAt;
  final Map<PollenType, PollenLevel> today;
  final Map<PollenType, PollenLevel> tomorrow;

  /// The pollen flying today, strongest first.
  List<(PollenType, PollenLevel)> get noticeableToday => [
    for (final MapEntry(:key, :value) in today.entries)
      if (value.isNoticeable) (key, value),
  ]..sort((a, b) => b.$2.index.compareTo(a.$2.index));

  @override
  bool operator ==(Object other) =>
      other is PollenForecast &&
      other.regionName == regionName &&
      other.issuedAt == issuedAt &&
      mapEquals(other.today, today) &&
      mapEquals(other.tomorrow, tomorrow);

  @override
  int get hashCode => Object.hash(
    regionName,
    issuedAt,
    Object.hashAll(today.entries.map((e) => (e.key, e.value))),
    Object.hashAll(tomorrow.entries.map((e) => (e.key, e.value))),
  );
}

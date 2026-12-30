import 'package:flutter/foundation.dart';

/// How severe a warning is, by the CAP levels NINA passes on.
enum WarningSeverity {
  extreme,
  severe,
  moderate,
  minor,
  unknown;

  /// The severity for a CAP `severity` value.
  static WarningSeverity fromCap(Object? value) => switch (value) {
    'Extreme' => extreme,
    'Severe' => severe,
    'Moderate' => moderate,
    'Minor' => minor,
    _ => unknown,
  };
}

/// One active warning for the district of Kleve, from NINA.
@immutable
class Warning {
  const new({
    required this.id,
    required this.headline,
    required this.severity,
    required this.provider,
    this.headlines = const {},
    this.sentAt,
  });

  final String id;
  final String headline;

  /// NINA's own translations by language code (`en`, `ar`, `tr` …).
  final Map<String, String> headlines;

  /// The headline in [languageCode], German when NINA has none.
  String headlineIn(String languageCode) => headlines[languageCode] ?? headline;
  final WarningSeverity severity;

  /// Who issued it: DWD, MOWAS, LHP, POLICE …
  final String provider;
  final DateTime? sentAt;

  @override
  bool operator ==(Object other) =>
      other is Warning &&
      other.id == id &&
      other.headline == headline &&
      mapEquals(other.headlines, headlines) &&
      other.severity == severity &&
      other.provider == provider &&
      other.sentAt == sentAt;

  @override
  int get hashCode => Object.hash(
    id,
    headline,
    Object.hashAllUnordered(headlines.entries.map((e) => (e.key, e.value))),
    severity,
    provider,
    sentAt,
  );
}

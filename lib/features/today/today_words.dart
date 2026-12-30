import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/features/pollen/pollen_forecast.dart';
import 'package:kalkar_kompakt/features/warnings/warning.dart';
import 'package:kalkar_kompakt/features/water_level/gauge_reading.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';

/// Why a source failed, in words.
String failureText(FetchFailure failure, AppLocalizations l10n) =>
    switch (failure) {
      NetworkFailure() => l10n.failureNetwork,
      StatusFailure(:final statusCode) => l10n.failureStatus(statusCode),
      FormatFailure() => l10n.failureFormat,
    };

/// The state a gauge level shows. Low water is information for shipping,
/// not a danger in town; above HSW shipping stops.
HorizontStatus gaugeStatus(GaugeLevel level) => switch (level) {
  GaugeLevel.low => HorizontStatus.info,
  GaugeLevel.normal => HorizontStatus.positive,
  GaugeLevel.high => HorizontStatus.warning,
  GaugeLevel.aboveHsw => HorizontStatus.critical,
  GaugeLevel.unknown => HorizontStatus.neutral,
};

/// The state a warning shows.
HorizontStatus warningStatus(WarningSeverity severity) => switch (severity) {
  WarningSeverity.extreme || WarningSeverity.severe => HorizontStatus.critical,
  WarningSeverity.moderate => HorizontStatus.warning,
  WarningSeverity.minor => HorizontStatus.info,
  WarningSeverity.unknown => HorizontStatus.neutral,
};

/// The state a pollen level shows.
HorizontStatus pollenStatus(PollenLevel level) => switch (level) {
  PollenLevel.none => HorizontStatus.positive,
  PollenLevel.noneToLow || PollenLevel.low => HorizontStatus.info,
  PollenLevel.lowToMedium || PollenLevel.medium => HorizontStatus.warning,
  PollenLevel.mediumToHigh || PollenLevel.high => HorizontStatus.critical,
  PollenLevel.unknown => HorizontStatus.neutral,
};

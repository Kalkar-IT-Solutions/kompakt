import 'package:flutter/foundation.dart';

/// The Rhine gauges around Kalkar, upstream first.
enum GaugeStation {
  rees('REES'),
  emmerich('EMMERICH');

  new(this.pegelOnlineName);

  /// The station's name in PEGELONLINE.
  final String pegelOnlineName;
}

/// Where the water stands compared to the gauge's marks.
enum GaugeLevel {
  /// Below mean low water (MNW).
  low,

  /// Between mean low and mean high water.
  normal,

  /// Above mean high water (MHW).
  high,

  /// Above the highest navigable water level (HSW): shipping stops.
  aboveHsw,

  /// No classification from the service.
  unknown;

  /// The level from PEGELONLINE's `stateMnwMhw` and `stateNswHsw`; HSW wins
  /// because it matters most.
  static GaugeLevel fromPegelOnline(Object? mnwMhw, Object? nswHsw) {
    if (nswHsw == 'high') return aboveHsw;
    return switch (mnwMhw) {
      'low' => low,
      'normal' => normal,
      'high' => high,
      _ => unknown,
    };
  }
}

/// The current water level at one gauge.
@immutable
class GaugeReading {
  const new({
    required this.station,
    required this.levelCm,
    required this.measuredAt,
    required this.level,
    this.riverKm,
  });

  final GaugeStation station;

  /// Water level above the gauge's zero, in centimetres.
  final double levelCm;
  final DateTime measuredAt;
  final GaugeLevel level;

  /// Position on the Rhine in kilometres.
  final double? riverKm;

  @override
  bool operator ==(Object other) =>
      other is GaugeReading &&
      other.station == station &&
      other.levelCm == levelCm &&
      other.measuredAt == measuredAt &&
      other.level == level &&
      other.riverKm == riverKm;

  @override
  int get hashCode => Object.hash(station, levelCm, measuredAt, level, riverKm);
}

import 'package:horizont/horizont.dart';

/// Horizont's window size classes; layouts branch on these, never on the
/// device.
enum WindowSize {
  compact,
  medium,
  expanded,
  large;

  static WindowSize forWidth(double width) => switch (width) {
    < HzBreakpoint.medium => compact,
    < HzBreakpoint.expanded => medium,
    < HzBreakpoint.large => expanded,
    _ => large,
  };

  /// The page's side margin: 16 on phones, 24 from 600.
  double get gutter => this == compact ? HzSpace.s16 : HzSpace.s24;
}

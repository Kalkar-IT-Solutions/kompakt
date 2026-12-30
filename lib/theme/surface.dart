import 'package:horizont/horizont.dart';
import 'package:material_ui/material_ui.dart';

/// Corner radii, shared with Tourenfuchs, Morgenausgabe and Busclear.
/// Buttons are capsules ([StadiumBorder]).
abstract final class Radii {
  static const BorderRadius card = BorderRadius.all(Radius.circular(20));

  /// Fields and messages.
  static const BorderRadius tile = BorderRadius.all(Radius.circular(14));

  /// Upper corners of a sheet.
  static const BorderRadius sheet = BorderRadius.vertical(
    top: Radius.circular(28),
  );

  /// Rounder than any control is high.
  static const BorderRadius capsule = BorderRadius.all(Radius.circular(99));
}

/// Rounded rectangle that lifts off the page: a wide soft shadow and a thin
/// one close below, the look of the cards shared with Tourenfuchs,
/// Morgenausgabe and Busclear. A deliberate exception to the Horizont guide,
/// which outlines cards and does without shadows.
///
/// The shadow belongs to the shape instead of a `BoxShadow`, so it works in
/// the component themes too. It is only drawn outside the shape. A
/// `Material` that clips would cut it off, hence [AppCard].
class LiftedBorder extends RoundedRectangleBorder {
  const new({super.side, super.borderRadius});

  /// Offset downwards, blur (sigma) and opacity of black.
  static const _shadows = [(4.0, 10.0, 0.12), (0.5, 1.5, 0.06)];

  /// How far the shadow reaches beyond the shape.
  static const _reach = 36.0;

  @override
  LiftedBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
  }) => LiftedBorder(
    side: side ?? this.side,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  LiftedBorder scale(double t) =>
      LiftedBorder(side: side.scale(t), borderRadius: borderRadius * t);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final shape = borderRadius.resolve(textDirection).toRRect(rect);
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(rect.inflate(_reach))
          ..addRRect(shape),
      );
    for (final (dy, sigma, alpha) in _shadows) {
      canvas.drawRRect(
        shape.shift(Offset(0, dy)),
        Paint()
          ..color = Colors.black.withValues(alpha: alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, sigma),
      );
    }
    canvas.restore();
    super.paint(canvas, rect, textDirection: textDirection);
  }
}

/// The edge of a lifted surface: none by day, a hairline at night, where a
/// shadow hardly shows, and a strong one with the system's "increase
/// contrast".
BorderSide surfaceEdge(
  HorizontColors c,
  Brightness brightness, {
  bool highContrast = false,
}) => switch (brightness) {
  _ when highContrast => BorderSide(color: c.lineStrong),
  Brightness.dark => BorderSide(color: c.line),
  Brightness.light => BorderSide.none,
};

/// The one card of the app: paper that lifts off the page, its content (and
/// the ink of its rows) clipped to the corners. Also for what floats on the
/// map, with another [radius] and [color].
class AppCard extends StatelessWidget {
  const new({
    required this.child,
    this.radius = Radii.card,
    this.color,
    super.key,
  });

  final Widget child;
  final BorderRadius radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = HorizontTheme.of(context).colors;
    return DecoratedBox(
      decoration: ShapeDecoration(shape: LiftedBorder(borderRadius: radius)),
      child: Material(
        color: color ?? c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: surfaceEdge(
            c,
            Theme.of(context).brightness,
            highContrast: MediaQuery.highContrastOf(context),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

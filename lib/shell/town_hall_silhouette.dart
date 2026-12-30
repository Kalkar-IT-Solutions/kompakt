import 'package:horizont/horizont.dart';
import 'package:material_ui/material_ui.dart';

/// The town hall of the app icon as a flat silhouette in one faint tone,
/// behind the start page like the beech behind the landing page of Kalkar
/// IT. Decoration only: no semantics, no hit testing.
class TownHallSilhouette extends StatelessWidget {
  const new({super.key});

  /// The drawing's box in the icon's coordinates (the icon is 100 wide,
  /// the horizon at 66.7).
  static const double left = 18;
  static const double right = 82;
  static const double bottom = 66.7;

  @override
  Widget build(BuildContext context) {
    final c = HorizontTheme.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.6,
          child: AspectRatio(
            aspectRatio: (right - left) / bottom,
            child: CustomPaint(
              painter: _TownHallPainter(isDark ? c.surface : c.sunken),
            ),
          ),
        ),
      ),
    );
  }
}

class _TownHallPainter extends CustomPainter {
  new(this.color);

  final Color color;

  /// Wall, turrets, roof, tower and spire as in the icon's partial
  /// (horizont web/partials/app-icon.html, "kalkar-kompakt").
  static final Path _shape = () {
    final p = Path()
      // The steep roof.
      ..addPolygon(const [
        Offset(25, 34.7),
        Offset(40, 15),
        Offset(60, 15),
        Offset(75, 34.7),
      ], true)
      // The block with its battlements.
      ..addRect(const Rect.fromLTRB(21, 34.7, 79, 66.7));
    for (var x = 23.4; x + 3 + 3.2 < 78; x += 6.2) {
      p.addRect(Rect.fromLTWH(x, 32.1, 3, 2.6));
    }
    // The corner turrets with two merlons each.
    for (final x in const [19.0, 72.4]) {
      p
        ..addRect(Rect.fromLTRB(x, 30, x + 8.6, 66.7))
        ..addRect(Rect.fromLTWH(x + 1.8, 27.6, 2.2, 2.4))
        ..addRect(Rect.fromLTWH(x + 5.6, 27.6, 2.2, 2.4));
    }
    return p
      // The tower, its gallery and spire, the cross on top.
      ..addRect(const Rect.fromLTRB(44.6, 24, 55.4, 66.7))
      ..addRect(const Rect.fromLTRB(43.4, 21.2, 56.6, 24.6))
      ..addPolygon(const [
        Offset(44.4, 21.2),
        Offset(50, 3.6),
        Offset(55.6, 21.2),
      ], true)
      ..addRect(const Rect.fromLTRB(49.5, 0.6, 50.5, 3.6))
      ..addRect(const Rect.fromLTRB(48.6, 1.4, 51.4, 2.2));
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.height / TownHallSilhouette.bottom;
    canvas
      ..scale(scale)
      ..translate(-TownHallSilhouette.left, 0)
      ..drawPath(_shape, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TownHallPainter old) => old.color != color;
}

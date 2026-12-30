import 'package:flutter/widgets.dart';
import 'package:horizont/horizont.dart';

/// Kalkar Kompakt as a product on Horizont: the accent "Backstein" and the
/// glyph.
///
/// Since Horizont 0.16.0 these decisions live here, not in Horizont. The
/// values mirror `tool/horizont/horizont.product.json` (the form Horizont's
/// web layer and tools read); `test/theme/product_test.dart` holds the two together and
/// checks the colours against Horizont's contrast rules. Change a colour in
/// both files.
const kalkarKompakt = HorizontProduct(
  id: 'kalkarKompakt',
  displayName: 'Kalkar Kompakt',
  accentName: 'Backstein',
  light: HzAccent(
    accent: Color(0xFFA2452C),
    onAccent: Color(0xFFFFFFFF),
    accentTint: Color(0xFFF6E7E1),
    accentText: Color(0xFF9A4129),
  ),
  dark: HzAccent(
    accent: Color(0xFFE8906F),
    onAccent: Color(0xFF24120C),
    accentTint: Color(0xFF2E1D17),
    accentText: Color(0xFFEE9F81),
  ),
  mark: HorizontGlyph(_townHall, thin: _tower),
);

// The town hall of Kalkar on the line. Drawn in a box of 100 by 100 with the
// horizon at 66.7; `HorizontMark` strokes it 7 wide with square caps. The
// source is `tool/horizont/mark/glyph.svg`.
Path _townHall() => Path()
  // The horizon.
  ..moveTo(4, 66.7)
  ..lineTo(96, 66.7)
  // The walls, the stepped gable and the spire of the tower.
  ..moveTo(22, 66.7)
  ..lineTo(22, 40)
  ..lineTo(34, 26)
  ..lineTo(43, 26)
  ..lineTo(43, 22)
  ..lineTo(50, 4)
  ..lineTo(57, 22)
  ..lineTo(57, 26)
  ..lineTo(66, 26)
  ..lineTo(78, 40)
  ..lineTo(78, 66.7);

/// The tower, set off from the walls down to the ground, at half the stroke.
Path _tower() => Path()
  ..moveTo(43, 26)
  ..lineTo(43, 66.7)
  ..moveTo(57, 26)
  ..lineTo(57, 66.7);

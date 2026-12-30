import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horizont/horizont.dart';
import 'package:horizont/testing.dart';
import 'package:kalkar_kompakt/theme/product.dart';

Color _hex(Object? v) =>
    Color(int.parse('FF${(v! as String).substring(1)}', radix: 16));

void main() {
  final json = jsonDecode(
    File('tool/horizont/horizont.product.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  test('the product holds the guard rails of Horizont', () {
    expectProductHoldsContrast(kalkarKompakt);
  });

  test('product.dart and horizont.product.json say the same', () {
    expect(kalkarKompakt.displayName, json['name']);
    expect(kalkarKompakt.accentName, json['accentName']);
    for (final (mode, accent) in [
      ('light', kalkarKompakt.light),
      ('dark', kalkarKompakt.dark),
    ]) {
      final m = json[mode] as Map<String, dynamic>;
      expect(accent.accent, _hex(m['accent']), reason: '$mode accent');
      expect(accent.onAccent, _hex(m['on-accent']), reason: '$mode on-accent');
      expect(
        accent.accentTint,
        _hex(m['accent-tint']),
        reason: '$mode accent-tint',
      );
      expect(
        accent.accentText,
        _hex(m['accent-text']),
        reason: '$mode accent-text',
      );
    }
    expect(kalkarKompakt.neutralDark, isNull);
    expect(json.containsKey('neutralDark'), isFalse);
    expect(kalkarKompakt.softLight, isNull);
    expect(json.containsKey('soft'), isFalse);
  });

  testWidgets('the mark draws the glyph', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: HorizontMark(
            kalkarKompakt,
            size: 48,
            color: Color(0xFF000000),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(kalkarKompakt.mark, isNotNull);
    expect(find.bySemanticsLabel('Kalkar Kompakt'), findsOneWidget);
  });
}

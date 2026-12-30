@Tags(['stadt'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/features/waste/waste_settings.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// The start page for the offer to the town: light, without warnings, a
/// district chosen; in logical pixels, rendered at twice the density.
const _screens = {'home_web': Size(1280, 660), 'home_phone': Size(375, 812)};

void main() {
  for (final MapEntry(key: name, value: size) in _screens.entries) {
    testWidgets(name, (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpApp(
        tester,
        size: size * 2,
        overrides: testOverrides(
          settings: const WasteSettings(districtId: '1'),
        ),
      );
      tester.view.devicePixelRatio = 2;
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../../build/stadt/img/$name.png'),
      );
    });
  }
}

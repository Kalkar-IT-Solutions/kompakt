@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/waste/waste_settings.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// Phone, iPad and the web app on a laptop, as the brief asks.
const _devices = {
  'phone': Size(375, 812),
  'ipad': Size(1024, 1366),
  'web': Size(1440, 900),
};

const List<(String, String)> _pages = [
  ('home', AppRoutes.home),
  ('weather', AppRoutes.weather),
  ('waste', AppRoutes.waste),
  ('events', AppRoutes.events),
  ('shopping', AppRoutes.shopping),
  ('info', AppRoutes.info),
  ('settings', AppRoutes.settings),
  ('sources', AppRoutes.sources),
  ('support', AppRoutes.support),
];

void main() {
  // The English app on the phone, light.
  testWidgets('phone_light_x1_en', (tester) async {
    await pumpApp(
      tester,
      overrides: testOverrides(
        tips: const OfferingTipStore(),
        device: const Locale('en'),
        warnings: Ok(testWarnings),
        settings: const WasteSettings(districtId: '1'),
      ),
    );
    for (final (page, route) in _pages) {
      await goTo(tester, route);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/${page}_phone_light_x1_en.png'),
      );
    }
  });

  for (final MapEntry(key: device, value: size) in _devices.entries) {
    for (final brightness in Brightness.values) {
      for (final scale in const [1.0, 2.0]) {
        final name = '${device}_${brightness.name}_x${scale.toInt()}';
        testWidgets(name, (tester) async {
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          await pumpApp(
            tester,
            size: size,
            textScale: scale,
            overrides: testOverrides(
              tips: const OfferingTipStore(),
              warnings: Ok(testWarnings),
              settings: const WasteSettings(districtId: '1'),
            ),
          );
          for (final (page, route) in _pages) {
            await goTo(tester, route);
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('goldens/${page}_$name.png'),
            );
          }
        });
      }
    }
  }
}

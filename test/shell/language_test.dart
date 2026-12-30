import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/language.dart';
import 'package:kalkar_kompakt/features/waste/waste_settings.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  group('resolveAppLocale', () {
    test('a German device gets German, every other one English', () {
      Locale on(String code) =>
          resolveAppLocale(AppLanguage.system, Locale(code));
      expect(on('de'), const Locale('de'));
      expect(on('en'), const Locale('en'));
      expect(on('uk'), const Locale('en'));
      expect(on('ar'), const Locale('en'));
    });

    test('a choice wins over the device', () {
      expect(
        resolveAppLocale(AppLanguage.de, const Locale('en')),
        const Locale('de'),
      );
      expect(
        resolveAppLocale(AppLanguage.en, const Locale('de')),
        const Locale('en'),
      );
    });
  });

  testWidgets('an Arabic device sees the app in English', (tester) async {
    await pumpApp(
      tester,
      size: const Size(375, 1600),
      overrides: testOverrides(
        device: const Locale('ar'),
        settings: const WasteSettings(districtId: '1'),
      ),
    );
    expect(find.text('Weather & Rhine'), findsOneWidget);
    // Waste types come in English from the seed.
    expect(
      find.text('Garden waste registration deadline, 12 noon'),
      findsOneWidget,
    );
  });

  testWidgets('the settings change the language', (tester) async {
    await pumpApp(tester, size: const Size(375, 1600));
    expect(find.text('Wetter & Rhein'), findsOneWidget);
    await goTo(tester, AppRoutes.settings);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    // The feedback on the same page goes along at once.
    expect(find.text('Send feedback'), findsOneWidget);
    expect(find.text('Feedback geben'), findsNothing);
  });
}

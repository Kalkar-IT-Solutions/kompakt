import 'package:flutter_test/flutter_test.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/home/home_tile.dart';
import 'package:kalkar_kompakt/features/waste/waste_settings.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/app_shell.dart';
import 'package:kalkar_kompakt/shell/areas.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

final List<String> _pages = [
  for (final a in AppArea.values)
    if (a != AppArea.map) a.route,
  AppRoutes.more,
];

const _phones = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

final Finder _tab = find.descendant(
  of: find.byType(FloatingTabs),
  matching: find.byType(InkWell),
);

void main() {
  testWidgets('a phone has six tiles and five tabs', (tester) async {
    await pumpApp(tester, size: const Size(375, 1600));
    expect(find.byType(HomeTile), findsNWidgets(6));
    expect(_tab, findsNWidgets(5));
    expect(find.textContaining('Kein Angebot der Stadt'), findsOneWidget);
  });

  testWidgets('the tabs float above the page, which scrolls clear of them', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(375, 700));
    final bar = tester.getRect(_tab.first);
    expect(bar.left, greaterThanOrEqualTo(HzSpace.s16));
    expect(tester.getRect(find.byType(CustomScrollView)).bottom, 700);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    final last = tester.getRect(find.textContaining('Kein Angebot'));
    expect(last.bottom, lessThan(bar.top));
  }, variant: _phones);

  testWidgets('the tab in use is told to screen readers', (tester) async {
    await pumpApp(tester);
    expect(
      tester.getSemantics(_tab.first),
      isSemantics(label: 'Start', isSelected: true, hasTapAction: true),
    );
    await tester.tap(find.text('Karte'));
    await tester.pump();
    expect(
      tester.getSemantics(_tab.first),
      isSemantics(label: 'Start', isSelected: false),
    );
  });

  testWidgets('the tabs grow with the text size and keep their words whole', (
    tester,
  ) async {
    await pumpApp(tester);
    final bar = find.byType(FloatingTabs);
    final word = find.descendant(of: bar, matching: find.text('Termine'));
    final before = (tester.getSize(bar), tester.getSize(word));
    await pumpApp(tester, textScale: 2);
    expect(tester.getSize(bar).height, greaterThan(before.$1.height));
    expect(tester.getSize(word).width, greaterThan(before.$2.width));
    expect(tester.getSize(word).width, lessThan(75));
    expect(tester.takeException(), isNull);
  }, variant: _phones);

  testWidgets('a wide window shows every area beside the page', (tester) async {
    await pumpApp(tester, size: const Size(840, 1200));
    expect(find.byType(FloatingTabs), findsNothing);
    await tester.tap(find.text('Vereine'));
    await tester.pumpAndSettle();
    // The rail leads everywhere, a way back would say the same twice.
    expect(find.text('Zurück'), findsNothing);
    expect(find.text('Vereine'), findsWidgets);
    expect(find.byType(HomeTile), findsNothing);
  });

  testWidgets('a tile with a tab switches to it, others lead back', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(375, 1600));
    Finder tile(AppArea area) =>
        find.byWidgetPredicate((w) => w is HomeTile && w.area == area);
    await tester.tap(tile(AppArea.events));
    await tester.pumpAndSettle();
    expect(find.text('Rat'), findsOneWidget);
    expect(find.text('Zurück'), findsNothing);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    await tester.tap(tile(AppArea.shopping));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zurück'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeTile), findsNWidgets(6));
  });

  testWidgets('areas under Mehr lead back there', (tester) async {
    await pumpApp(tester, size: const Size(375, 1600), route: AppRoutes.more);
    await tester.tap(find.text('Vereine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zurück'));
    await tester.pumpAndSettle();
    expect(find.text('Einstellungen'), findsOneWidget);
  });

  testWidgets('a page opened from a link goes back to the start', (
    tester,
  ) async {
    await pumpApp(tester, route: AppRoutes.info);
    await tester.tap(find.text('Zurück'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeTile), findsNWidgets(6));
  });

  testWidgets('active warnings stand above the tiles', (tester) async {
    await pumpApp(
      tester,
      size: const Size(375, 1600),
      overrides: testOverrides(warnings: Ok(testWarnings)),
    );
    expect(find.text('Hochwasser am Rhein'), findsOneWidget);
    expect(find.text('1 Warnung für den Kreis Kleve'), findsOneWidget);
  });

  for (final size in const [Size(375, 812), Size(800, 1000), Size(1400, 900)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('no overflow at ${size.width} wide, text ×$scale', (
        tester,
      ) async {
        await pumpApp(
          tester,
          size: size,
          textScale: scale,
          overrides: testOverrides(
            warnings: Ok(testWarnings),
            settings: const WasteSettings(districtId: '1'),
          ),
        );
        for (final page in _pages) {
          await goTo(tester, page);
          // Scroll through the page so every sliver is laid out.
          final scrollable = find.descendant(
            of: find.byType(CustomScrollView).hitTestable(),
            matching: find.byType(Scrollable),
          );
          for (var i = 0; i < 12; i++) {
            await tester.drag(scrollable.first, const Offset(0, -600));
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull, reason: page);
        }
      });
    }
  }
}

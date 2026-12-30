import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// Taps it in the middle of the screen, clear of the tab bar.
Future<void> _open(WidgetTester tester, Finder button) async {
  await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a list shown in full stays so after scrolling away', (
    tester,
  ) async {
    await pumpApp(tester, route: AppRoutes.food);
    final more = find.byType(MoreButton);
    final before = more.evaluate().length;
    expect(before, greaterThan(0));
    await _open(tester, more.first);
    expect(more.evaluate(), hasLength(before - 1));
    final page = find.byType(Scrollable).first;
    await tester.fling(page, const Offset(0, -6000), 9000);
    await tester.pumpAndSettle();
    await tester.fling(page, const Offset(0, 6000), 9000);
    await tester.pumpAndSettle();
    expect(more.evaluate(), hasLength(before - 1));
  });

  testWidgets('turning the phone keeps the open page as it is', (tester) async {
    await pumpApp(tester, route: AppRoutes.food);
    final more = find.byType(MoreButton);
    final before = more.evaluate().length;
    await _open(tester, more.first);
    tester.view.physicalSize =
        const Size(844, 390) * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
    expect(find.byType(MoreButton).evaluate(), hasLength(before - 1));
  });

  testWidgets('the next days fit with very large text', (tester) async {
    await pumpApp(tester, textScale: 2, route: AppRoutes.weather);
    await unfold(tester, 'Nächste Tage');
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings fit with the largest text of iOS', (tester) async {
    await pumpApp(tester, textScale: 3, route: AppRoutes.settings);
    expect(tester.takeException(), isNull);
  });
}

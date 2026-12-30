import 'package:flutter_test/flutter_test.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  testWidgets('shows weather, gauges and the calm warning state', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(375, 2000),
      route: AppRoutes.weather,
    );
    expect(find.text('Kalkar und der Rhein'), findsOneWidget);
    expect(find.text('Regen'), findsOneWidget);
    expect(find.text('10,9 °C'), findsOneWidget);
    expect(find.text('Wind 15 km/h S'), findsOneWidget);
    expect(find.textContaining('Station Xanten'), findsNothing);
    await unfold(tester, 'Einzelheiten');
    expect(find.text('15 km/h S'), findsOneWidget);
    expect(find.text('Station Xanten · 18:30'), findsOneWidget);
    expect(find.text('90 cm'), findsOneWidget);
    expect(find.text('50 cm'), findsOneWidget);
    expect(find.text('Rhein-km 837,4 · 18:45'), findsOneWidget);
    expect(find.text('Keine Warnungen für den Kreis Kleve'), findsOneWidget);
  });

  testWidgets('every state has word and glyph, and a screen-reader label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(
      tester,
      size: const Size(375, 2000),
      route: AppRoutes.weather,
      overrides: testOverrides(warnings: Ok(testWarnings)),
    );
    final badges = tester.widgetList<HorizontBadge>(find.byType(HorizontBadge));
    expect(
      badges.map((b) => (b.status, b.label)),
      containsAll([
        (HorizontStatus.critical, 'Schwer'),
        (HorizontStatus.info, 'Niedrigwasser'),
      ]),
    );
    expect(find.bySemanticsLabel('Schwer'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Niedrigwasser')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a source that never answered says why and offers a retry', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(375, 2000),
      route: AppRoutes.weather,
      overrides: testOverrides(weather: const Err(NetworkFailure())),
    );
    expect(
      find.text('Wetter nicht abrufbar: Keine Verbindung'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextButton, 'Erneut versuchen'), findsOneWidget);
    // The other sources still show.
    expect(find.text('90 cm'), findsOneWidget);
  });
}

@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/community/flag_sheet.dart';
import 'package:kalkar_kompakt/features/community/report_sheet.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/ortsteil_button.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// The sheets on a phone, light and dark.
void main() {
  for (final brightness in Brightness.values) {
    Future<void> open(WidgetTester tester, String route) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpApp(tester, route: route, overrides: testOverrides());
    }

    Future<void> shows(WidgetTester tester, String name) async {
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/sheet_${name}_${brightness.name}.png'),
      );
    }

    testWidgets('Ortsteil ${brightness.name}', (tester) async {
      await open(tester, AppRoutes.home);
      await tester.tap(find.byType(OrtsteilButton));
      await shows(tester, 'ortsteil');
    });

    testWidgets('map topics and a place ${brightness.name}', (tester) async {
      await open(tester, AppRoutes.map);
      await tester.tap(find.bySemanticsLabel('Auf der Karte zeigen'));
      await shows(tester, 'topics');
      await tester.tap(find.widgetWithText(ListTile, 'Gesundheit'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Nicolai-Apotheke'));
      await shows(tester, 'place');
    });

    testWidgets('report ${brightness.name}', (tester) async {
      await open(tester, AppRoutes.events);
      showReportSheet(
        tester.element(find.byType(Scaffold).last),
        ReportKind.event,
      ).ignore();
      await shows(tester, 'report');
    });

    testWidgets('flag ${brightness.name}', (tester) async {
      await open(tester, AppRoutes.events);
      showFlagSheet(
        tester.element(find.byType(Scaffold).last),
        'e1',
        'Laternenbasteln',
      ).ignore();
      await shows(tester, 'flag');
    });
  }
}

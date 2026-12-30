import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  test('the forecast: hours ahead, whole days after today', () {
    final now = DateTime(2026, 10, 27, 9, 30);
    final hours = testForecast.nextHours(now);
    expect(hours, isNotEmpty);
    expect(hours.every((h) => h.at.hour % 3 == 0), isTrue);
    expect(hours.first.at.isBefore(now), isFalse);
    final days = testForecast.days(CalendarDate.of(now));
    expect(days, isNotEmpty);
    expect(days.first.day, const CalendarDate(2026, 10, 28));
    for (final d in days) {
      expect(d.minCelsius! <= d.maxCelsius!, isTrue);
    }
  });

  testWidgets('the weather page shows the forecast under the reading', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(390, 3000),
      route: AppRoutes.weather,
    );
    expect(find.bySemanticsLabel(RegExp('^Nächste Stunden')), findsOneWidget);
    expect(find.textContaining('MOSMIX'), findsNothing);
    await unfold(tester, 'Nächste Tage');
    expect(find.textContaining('MOSMIX'), findsOneWidget);
  });

  testWidgets('the weather page links to Wetter am Niederrhein', (
    tester,
  ) async {
    final links = RecordingLinkLauncher();
    await pumpApp(
      tester,
      size: const Size(390, 3000),
      route: AppRoutes.weather,
      overrides: testOverrides(links: links),
    );
    await unfold(tester, 'Wetter am Niederrhein');
    expect(find.textContaining('aktualisiert'), findsOneWidget);
    await tester.tap(find.textContaining('Hubert Reyers').last);
    expect(links.opened, [Uri.https('wetter-niederrhein.de', '/')]);
  });
}

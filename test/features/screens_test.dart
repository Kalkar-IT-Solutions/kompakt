import 'package:flutter_test/flutter_test.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/notifications/notification_gateway.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/waste/waste_settings.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  const tall = Size(375, 3000);

  group('waste', () {
    testWidgets('finding the street chooses the district', (tester) async {
      await pumpApp(tester, size: tall);
      await goTo(tester, AppRoutes.waste);
      // The district dropdown has a text field too; take the street's.
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(HorizontField, 'Straße'),
          matching: find.byType(TextField),
        ),
        'Ackerst',
      );
      await tester.pump();
      await tester.tap(find.text('Ackerstraße'));
      await tester.pumpAndSettle();
      expect(find.text('Nächste Abfuhren'), findsOneWidget);
      expect(find.text('Restabfall, Altpapier'), findsWidgets);
      expect(find.byType(HorizontEmptyHint), findsNothing);
    });

    testWidgets('on the web the reminder says where it is available', (
      tester,
    ) async {
      await pumpApp(
        tester,
        size: tall,
        overrides: testOverrides(
          settings: const WasteSettings(districtId: '1'),
          notifications: const UnsupportedNotificationGateway(),
        ),
      );
      await goTo(tester, AppRoutes.waste);
      expect(find.byType(Switch), findsNothing);
      expect(
        find.text(
          'Erinnerungen gibt es in den Apps für iPhone, iPad und Android.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('the start page shows the next pickup', (tester) async {
      await pumpApp(
        tester,
        size: tall,
        overrides: testOverrides(
          settings: const WasteSettings(districtId: '2'),
        ),
      );
      expect(find.text('Mi. 28.10.'), findsOneWidget);
      expect(find.text('in 2 Tagen'), findsOneWidget);
      expect(find.text('Anmeldeschluss Grünschnitt, 12 Uhr'), findsOneWidget);
    });

    testWidgets('without a district the tile leads to the waste page', (
      tester,
    ) async {
      await pumpApp(tester, size: tall);
      await tester.tap(find.text('Noch kein Bezirk gewählt.'));
      await tester.pumpAndSettle();
      expect(find.text('Straße'), findsOneWidget);
    });
  });

  group('events', () {
    testWidgets('the council filter shows only council meetings', (
      tester,
    ) async {
      await pumpApp(tester, size: tall);
      await goTo(tester, AppRoutes.events);
      await tester.tap(find.text('Rat'));
      await tester.pumpAndSettle();
      final rows = tester.widgetList<EventRow>(find.byType(EventRow));
      expect(rows, isNotEmpty);
      expect(rows.every((r) => r.event.kind == EventKind.council), isTrue);
    });
  });

  group('info', () {
    testWidgets('facts, gazette and the note that it is not the town', (
      tester,
    ) async {
      final links = RecordingLinkLauncher();
      await pumpApp(
        tester,
        size: tall,
        overrides: testOverrides(links: links),
      );
      await goTo(tester, AppRoutes.info);
      // Emergency numbers first, then the pharmacies on duty.
      expect(find.text('Notfall'), findsOneWidget);
      await tester.tap(find.text('112 · Feuerwehr und Rettungsdienst'));
      expect(find.text('Apotheken im Notdienst'), findsOneWidget);
      // The town hall says whether it is open; the rest on a tap.
      expect(find.text('02824 13-0'), findsNothing);
      await unfold(tester, 'Rathaus');
      final page = find.descendant(
        of: find.byType(CustomScrollView).hitTestable(),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('02824 13-0'),
        300,
        scrollable: page,
      );
      // Monday, 26 October, 19:00; the recycling centre opens then too.
      expect(find.text('Geschlossen · öffnet Di. 27.10., 08:00'), findsWidgets);
      expect(find.text('Markt 20, 47546 Kalkar'), findsOneWidget);
      await tester.tap(find.text('02824 13-0'));
      expect(links.opened, [Uri.parse('tel:112'), Uri.parse('tel:+492824130')]);
      await unfold(tester, 'Amtsblatt');
      await tester.scrollUntilVisible(
        find.text('Amtsblatt 17/2026'),
        300,
        scrollable: page,
      );
      // The page is long; the note sits at its foot.
      await tester.scrollUntilVisible(
        find.textContaining('Kein Angebot der Stadt Kalkar'),
        400,
        scrollable: page,
      );
    });
  });

  testWidgets('pollen: kind and level as a badge', (tester) async {
    await pumpApp(tester, size: tall, route: AppRoutes.weather);
    expect(find.text('Hasel'), findsOneWidget);
    final badge = tester.widget<HorizontBadge>(
      find.widgetWithText(HorizontBadge, 'keine bis gering'),
    );
    expect(badge.status, HorizontStatus.info);
  });
}

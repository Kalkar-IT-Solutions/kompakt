import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/events/my_calendar.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/waste/waste_calendar.dart';
import 'package:kalkar_kompakt/features/waste/waste_settings.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  test('the agenda holds saved events and pickups, pickups first', () {
    final concert = TownEvent(
      title: 'Konzert',
      kind: EventKind.event,
      start: DateTime(2026, 11, 2, 19),
    );
    final other = TownEvent(
      title: 'Markt',
      kind: EventKind.event,
      start: DateTime(2026, 11, 3, 9),
    );
    const pickup = WastePickup(
      date: CalendarDate(2026, 11, 2),
      types: [WasteType(id: 'r', name: 'Restabfall')],
    );
    final agenda = buildAgenda(
      events: [concert, other],
      saved: {savedEventKey(concert)},
      pickups: [pickup],
    );
    expect(agenda.map((e) => e.runtimeType), [PickupEntry, EventEntry]);
    expect((agenda.last as EventEntry).event, concert);
  });

  testWidgets('a starred event appears in my calendar with the pickups', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(375, 3000),
      route: AppRoutes.events,
      overrides: testOverrides(settings: const WasteSettings(districtId: '1')),
    );
    final first = tester.widget<EventRow>(find.byType(EventRow).first).event;
    await tester.tap(find.byTooltip('Termin merken').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Gemerkt, aus dem Kalender nehmen'), findsOneWidget);

    await tester.tap(find.text('Mein Kalender'));
    await tester.pumpAndSettle();
    final rows = tester.widgetList<EventRow>(find.byType(EventRow));
    expect(rows.map((r) => r.event), [first]);
    expect(find.text('Restabfall, Altpapier'), findsWidgets);
  });

  testWidgets('an empty calendar says how to fill it', (tester) async {
    await pumpApp(tester, size: const Size(375, 2000), route: AppRoutes.events);
    await tester.tap(find.text('Mein Kalender'));
    await tester.pumpAndSettle();
    expect(find.text('Noch nichts gemerkt.'), findsOneWidget);
    expect(
      find.text('Mit gewähltem Bezirk stehen auch die Abfuhrtermine hier.'),
      findsOneWidget,
    );
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/partners/partners.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

Partner _partner(
  String id, {
  List<String> ortsteile = const [],
  Set<PartnerSlot> slots = const {PartnerSlot.waste},
  CalendarDate? until,
}) => Partner(
  id: id,
  name: 'Betrieb $id',
  text: 'Frisch aus Kalkar.',
  url: Uri.parse('https://example.org/$id'),
  slots: slots,
  ortsteile: ortsteile,
  until: until,
);

const _today = CalendarDate(2026, 10, 26);

void main() {
  group('who stands in a slot', () {
    test('a partner of the chosen Ortsteil comes first', () {
      final board = PartnerBoard(
        partners: [
          _partner('a'),
          _partner('w', ortsteile: ['wissel']),
        ],
        vacancySlots: const {},
      );
      expect(board.at(PartnerSlot.waste, _today, 'wissel')?.id, 'w');
      expect(board.at(PartnerSlot.waste, _today, 'grieth')?.id, 'a');
      expect(board.at(PartnerSlot.waste, _today, null)?.id, 'a');
    });

    test('other slots and ended bookings stay empty', () {
      final board = PartnerBoard(
        partners: [_partner('old', until: const CalendarDate(2026, 10, 1))],
        vacancySlots: const {},
      );
      expect(board.at(PartnerSlot.waste, _today, null), isNull);
      expect(board.at(PartnerSlot.events, _today, null), isNull);
    });

    test('the backend answer is read', () {
      final board = parsePartnerBoard({
        'contact': 'mailto:hi@kalkar-it.de',
        'vacancySlots': ['waste', 'nope'],
        'partners': [
          {
            'id': 'x',
            'name': 'X',
            'text': 'T',
            'url': 'https://x.de',
            'slots': ['info'],
            'ortsteile': ['wissel'],
          },
        ],
      })!;
      expect(board.vacancySlots, {PartnerSlot.waste});
      expect(board.partners.single.slots, {PartnerSlot.info});
    });
  });

  group('on the page', () {
    testWidgets('switched off, no slot shows', (tester) async {
      await pumpApp(
        tester,
        size: const Size(375, 4000),
        route: AppRoutes.waste,
        overrides: testOverrides(
          partners: Ok(
            PartnerBoard(partners: [_partner('a')], vacancySlots: const {}),
          ),
        ),
      );
      expect(find.text('Betrieb a'), findsNothing);
    });

    testWidgets('a partner is labelled as an advertisement', (tester) async {
      await pumpApp(
        tester,
        size: const Size(375, 4000),
        route: AppRoutes.waste,
        overrides: testOverrides(
          partnersEnabled: true,
          partners: Ok(
            PartnerBoard(partners: [_partner('a')], vacancySlots: const {}),
          ),
        ),
      );
      expect(find.text('Anzeige · Partner vor Ort'), findsOneWidget);
      expect(find.text('Betrieb a'), findsOneWidget);
    });

    testWidgets('a free slot invites quietly, the start page stays free', (
      tester,
    ) async {
      final board = PartnerBoard(
        partners: const [],
        vacancySlots: const {PartnerSlot.events},
        contact: Uri.parse('mailto:hi@kalkar-it.de'),
      );
      await pumpApp(
        tester,
        size: const Size(375, 1600),
        overrides: testOverrides(partnersEnabled: true, partners: Ok(board)),
      );
      expect(find.text('Ihr Betrieb hier?'), findsNothing);
      await goTo(tester, AppRoutes.events);
      await tester.scrollUntilVisible(
        find.text('Ihr Betrieb hier?'),
        800,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).hitTestable(),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Ihr Betrieb hier?'), findsOneWidget);
    });
  });
}

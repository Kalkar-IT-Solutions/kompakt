import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/features/support/tip_store.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

class _FakeTipStore implements TipStore {
  final _outcomes = StreamController<TipOutcome>.broadcast();
  final List<Tip> bought = [];

  bool get isHeard => _outcomes.hasListener;

  /// The store's dialog is open until it settles or is closed.
  Completer<void> _dialog = Completer();

  void settle(TipOutcome o) {
    _outcomes.add(o);
    close();
  }

  void close() {
    _dialog.complete();
    _dialog = Completer();
  }

  @override
  Future<List<TipOffer>> offers() async => const [
    (tip: Tip.small, price: '1,99 €'),
    (tip: Tip.large, price: '9,99 €'),
  ];

  @override
  Stream<TipOutcome> get outcomes => _outcomes.stream;

  @override
  Future<void> buy(Tip tip) {
    bought.add(tip);
    return _dialog.future;
  }
}

void main() {
  testWidgets('without a store the page asks for nothing', (tester) async {
    await pumpApp(tester, route: AppRoutes.support);
    expect(find.text('Frei und quelloffen'), findsOneWidget);
    expect(find.text('Trinkgeld'), findsNothing);
    expect(find.text('Einen Kaffee ausgeben'), findsNothing);
    expect(find.text('Quelltext auf GitHub'), findsOneWidget);
  });

  testWidgets('a tip is bought once and thanked for', (tester) async {
    final store = _FakeTipStore();
    await pumpApp(
      tester,
      size: const Size(375, 1600),
      overrides: testOverrides(tips: store),
    );
    // Purchases approved later arrive without the page being open.
    expect(store.isHeard, isTrue);
    await goTo(tester, AppRoutes.support);
    expect(find.text('Mittleres Trinkgeld'), findsNothing);
    await tester.tap(find.text('1,99 €'));
    await tester.tap(find.text('9,99 €'));
    await tester.pumpAndSettle();
    expect(store.bought, [Tip.small]);
    store.settle(TipOutcome.paid);
    await tester.pumpAndSettle();
    expect(find.text('Vielen Dank für Ihre Unterstützung.'), findsOneWidget);
    await tester.tap(find.text('9,99 €'));
    await tester.pumpAndSettle();
    expect(store.bought, [Tip.small, Tip.large]);
    // Closed without a word: the tips can be chosen again.
    store.close();
    await tester.pumpAndSettle();
    await tester.tap(find.text('1,99 €'));
    await tester.pumpAndSettle();
    expect(store.bought, [Tip.small, Tip.large, Tip.small]);
    store.close();
    await tester.pumpAndSettle();
  });
}

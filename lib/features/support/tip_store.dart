import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// The three voluntary tips, the same as in Rechenfaden. They are
/// consumables in both stores and unlock nothing.
enum Tip {
  small,
  medium,
  large;

  String get productId => 'de.kalkarit.kompakt.tip.$name';

  static Tip? of(String productId) =>
      values.where((t) => t.productId == productId).firstOrNull;
}

/// A tip with its price as the store words it.
typedef TipOffer = ({Tip tip, String price});

enum TipOutcome { paid, pending, cancelled, failed }

/// The store behind the tips; tests bring their own.
abstract interface class TipStore {
  /// The tips on offer, small to large; empty where nothing is sold.
  Future<List<TipOffer>> offers();

  /// What became of purchases, also of those approved later.
  Stream<TipOutcome> get outcomes;

  /// Opens the store's dialog; the result comes through [outcomes].
  Future<void> buy(Tip tip);
}

/// The web app and builds with `PURCHASES=false`.
final class NoTipStore implements TipStore {
  const new();

  @override
  Future<List<TipOffer>> offers() async => const [];

  @override
  Stream<TipOutcome> get outcomes => const Stream.empty();

  @override
  Future<void> buy(Tip tip) async {}
}

final class SystemTipStore implements TipStore {
  final _products = <Tip, ProductDetails>{};

  InAppPurchase get _store => InAppPurchase.instance;

  @override
  Future<List<TipOffer>> offers() async {
    try {
      if (!await _store.isAvailable()) return const [];
      final answer = await _store.queryProductDetails({
        for (final t in Tip.values) t.productId,
      });
      for (final p in answer.productDetails) {
        if (Tip.of(p.id) case final Tip t) _products[t] = p;
      }
    } on Exception catch (e) {
      debugPrint('Tips: $e');
    }
    return [
      for (final t in Tip.values)
        if (_products[t] case final ProductDetails p) (tip: t, price: p.price),
    ];
  }

  @override
  Stream<TipOutcome> get outcomes => _store.purchaseStream.asyncExpand(
    (purchases) => Stream.fromIterable(purchases).asyncMap(_settle),
  );

  /// Every purchase has to be completed, or the store brings it up again.
  Future<TipOutcome> _settle(PurchaseDetails p) async {
    if (p.pendingCompletePurchase && p.status != PurchaseStatus.pending) {
      await _store.completePurchase(p);
    }
    return switch (p.status) {
      PurchaseStatus.purchased || PurchaseStatus.restored => TipOutcome.paid,
      PurchaseStatus.pending => TipOutcome.pending,
      PurchaseStatus.canceled => TipOutcome.cancelled,
      PurchaseStatus.error => TipOutcome.failed,
    };
  }

  @override
  Future<void> buy(Tip tip) async {
    final product = _products[tip];
    if (product == null) return;
    final sent = await _store.buyConsumable(
      purchaseParam: PurchaseParam(productDetails: product),
    );
    if (!sent) throw Exception('the store did not take the request');
  }
}

final tipStoreProvider = Provider<TipStore>(
  (ref) => kIsWeb || const String.fromEnvironment('PURCHASES') == 'false'
      ? const NoTipStore()
      : SystemTipStore(),
);

/// Where the web app can link to a donation; the stores do not allow that
/// inside their apps.
final donationUrlProvider = Provider<Uri?>(
  (ref) => kIsWeb ? Uri.https('buymeacoffee.com', '/regetskcob') : null,
);

class TipJar {
  const new({required this.offers, this.buying, this.last});

  final List<TipOffer> offers;

  /// The tip whose dialog is open.
  final Tip? buying;
  final TipOutcome? last;
}

/// Loads the offers and follows a purchase to its end. The app listens from
/// its start on: a purchase approved later has to be completed, or the
/// store refunds it.
class TipJarNotifier extends AsyncNotifier<TipJar> {
  @override
  Future<TipJar> build() async {
    final store = ref.watch(tipStoreProvider);
    final following = store.outcomes.listen(
      _onOutcome,
      onError: (Object e) {
        debugPrint('Tips: $e');
        _onOutcome(TipOutcome.failed);
      },
    );
    ref.onDispose(following.cancel);
    return TipJar(offers: await store.offers());
  }

  void _onOutcome(TipOutcome outcome) {
    final jar = state.value;
    if (jar != null) {
      state = AsyncData(TipJar(offers: jar.offers, last: outcome));
    }
  }

  Future<void> buy(Tip tip) async {
    final jar = state.value;
    if (jar == null || jar.buying != null) return;
    state = AsyncData(TipJar(offers: jar.offers, buying: tip));
    try {
      await ref.read(tipStoreProvider).buy(tip);
    } on Exception catch (e) {
      debugPrint('Tips: $e');
      if (ref.mounted) _onOutcome(TipOutcome.failed);
    }
    // A store may close its dialog without a word; the tips stay usable.
    if (ref.mounted && state.value?.buying == tip) {
      state = AsyncData(TipJar(offers: jar.offers));
    }
  }
}

final tipJarProvider = AsyncNotifierProvider<TipJarNotifier, TipJar>(
  TipJarNotifier.new,
);

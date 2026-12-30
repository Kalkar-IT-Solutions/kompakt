import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/features/farm_shops/farm_shop.dart';
import 'package:kalkar_kompakt/features/farm_shops/farm_shops_screen.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:material_ui/material_ui.dart';

/// Where to eat and drink, by kind: open places first, a few at once.
class FoodScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(clockProvider).now();
    final places = ref.watch(foodPlacesProvider).value;
    final ortsteil = ref.watch(currentOrtsteilProvider);
    final here = sortedShops([
      for (final p in places ?? const <FarmShop>[])
        if (ortsteil == null || p.ortsteil == ortsteil.id) p,
    ], now);
    final elsewhere = sortedShops([
      if (ortsteil != null)
        for (final p in places ?? const <FarmShop>[])
          if (p.ortsteil != ortsteil.id) p,
    ], now);
    final kinds = <FarmShopKind, List<FarmShop>>{};
    for (final p in here) {
      kinds.putIfAbsent(p.kind, () => []).add(p);
    }
    return DestinationPage(
      kennung: ortsteil?.name ?? l10n.place,
      title: l10n.foodTitle,
      slivers: [
        SliverSections(
          children: [
            if (places == null)
              PageSection(
                children: [
                  HorizontStatusLine(HorizontStatus.neutral, l10n.loading),
                ],
              )
            else ...[
              if (here.isEmpty)
                PageSection(
                  children: [
                    HorizontStatusLine(
                      HorizontStatus.info,
                      l10n.foodEmpty(ortsteil?.name ?? l10n.place),
                    ),
                  ],
                ),
              for (final MapEntry(key: kind, value: list) in kinds.entries)
                PageSection(
                  title: l10n.farmKind(kind.name),
                  children: [
                    ShortList(
                      key: ValueKey('${kind.name} ${ortsteil?.id}'),
                      rows: [for (final p in list) FarmShopRow(shop: p)],
                    ),
                  ],
                ),
              if (elsewhere.isNotEmpty) ...[
                const SizedBox(height: HzSpace.s16),
                OtherShops(title: l10n.foodElsewhere, shops: elsewhere),
              ],
              SourceNote(l10n.foodSource),
            ],
          ],
        ),
      ],
    );
  }
}

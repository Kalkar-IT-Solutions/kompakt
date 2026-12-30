import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/core/opening_hours.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/community/correction_sheet.dart';
import 'package:kalkar_kompakt/features/community/report_sheet.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/farm_shops/farm_shop.dart';
import 'package:kalkar_kompakt/features/local/local_info.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:material_ui/material_ui.dart';

/// Open places first, then by name; those of the chosen Ortsteil ahead.
List<FarmShop> sortedShops(
  Iterable<FarmShop> shops,
  DateTime now, {
  String? chosen,
}) {
  int rank(FarmShop s) =>
      (chosen != null && s.ortsteil != chosen ? 2 : 0) +
      (s.isOpenAt(now) ? 0 : 1);
  return shops.toList()..sort(
    (a, b) => switch (rank(a).compareTo(rank(b))) {
      0 => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      final c => c,
    },
  );
}

/// Where to buy food: the markets, the shops of the town (supermarkets,
/// bakers, butchers, chemist), then the farm shops, huts and vending
/// machines; those outside Kalkar behind a tap.
class FarmShopsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(clockProvider).now();
    final farms = ref.watch(farmShopsProvider).value;
    final townShops = ref.watch(townShopsProvider).value ?? const <FarmShop>[];
    final info = ref.watch(localInfoProvider).value;
    final ortsteil = ref.watch(currentOrtsteilProvider);
    final chosen = ortsteil?.id;
    // Single markets on a date are in the events.
    final markets = [
      for (final m in info?.marketsIn(chosen) ?? const <Market>[])
        if (m.isRegular) m,
    ];
    final shops = sortedShops(townShops, now, chosen: chosen);
    final here = sortedShops([
      for (final s in farms ?? const <FarmShop>[])
        if (chosen == null ? s.ortsteil != 'umgebung' : s.ortsteil == chosen) s,
    ], now);
    final near = sortedShops([
      for (final s in farms ?? const <FarmShop>[])
        if (chosen == null ? s.ortsteil == 'umgebung' : s.ortsteil != chosen) s,
    ], now);
    return DestinationPage(
      kennung: ortsteil?.name ?? l10n.place,
      title: l10n.shoppingTitle,
      slivers: [
        SliverSections(
          children: [
            if (farms == null)
              PageSection(
                children: [
                  HorizontStatusLine(HorizontStatus.neutral, l10n.loading),
                ],
              )
            else ...[
              if (markets.isNotEmpty)
                PageSection(
                  title: l10n.shoppingMarkets,
                  children: [
                    RowCard(rows: [for (final m in markets) MarketRow(m)]),
                  ],
                ),
              if (shops.isNotEmpty)
                PageSection(
                  title: l10n.shoppingShops,
                  children: [
                    ShortList(
                      key: ValueKey('shops $chosen'),
                      count: 5,
                      rows: [for (final s in shops) FarmShopRow(shop: s)],
                    ),
                  ],
                ),
              PageSection(
                title: l10n.farmShopsTitle,
                children: [
                  if (here.isEmpty)
                    HorizontStatusLine(
                      HorizontStatus.info,
                      l10n.farmEmpty(ortsteil?.name ?? l10n.place),
                    )
                  else
                    ShortList(
                      key: ValueKey('farms $chosen'),
                      count: 5,
                      rows: [for (final s in here) FarmShopRow(shop: s)],
                    ),
                  if (near.isNotEmpty)
                    OtherShops(title: l10n.farmShopsNearby, shops: near),
                ],
              ),
              const ReportInvite(kind: ReportKind.hofladen),
              SourceNote(l10n.farmSource),
              SourceNote(l10n.shopsSource),
            ],
          ],
        ),
      ],
    );
  }
}

/// The places outside the chosen Ortsteil, folded: title and count first.
class OtherShops extends StatefulWidget {
  const new({required this.title, required this.shops, super.key});

  final String title;
  final List<FarmShop> shops;

  @override
  State<OtherShops> createState() => _OtherShopsState();
}

class _OtherShopsState extends State<OtherShops> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    if (!_isOpen) {
      return Padding(
        padding: const EdgeInsets.only(top: HzSpace.s8),
        child: RowCard(
          rows: [
            NavRow(
              label: widget.title,
              value: '${widget.shops.length}',
              onTap: () => setState(() => _isOpen = true),
            ),
          ],
        ),
      );
    }
    return PageSection(
      title: widget.title,
      children: [
        RowCard(rows: [for (final s in widget.shops) FarmShopRow(shop: s)]),
      ],
    );
  }
}

/// A regular market: when and where, and its page.
class MarketRow extends ConsumerWidget {
  const new(this.market, {super.key});

  final Market market;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FoldRow(
    title: market.name,
    lines: [
      MetaText([?market.when, ?market.time].join(horizontMetaSeparator)),
    ],
    details: [
      if (market.place case final String place) MetaText(place),
      ActionRow(
        label: AppLocalizations.of(context).openLink,
        detail: market.source.host,
        symbol: HorizontSymbols.openInNew,
        onTap: (_) => openLink(context, ref, market.source),
      ),
    ],
  );
}

/// One shop or place to eat: name, kind and whether it is open now. What
/// it offers, its hours, the address and the ways there on a tap.
class FarmShopRow extends ConsumerWidget {
  const new({required this.shop, super.key});

  final FarmShop shop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final now = ref.watch(clockProvider).now();
    final info = ref.watch(localInfoProvider).value;
    final s = shop;
    final (status, state) = switch (s.hours?.stateAt(now)) {
      _ when s.isAlwaysOpen => (HorizontStatus.positive, l10n.farmAlways),
      OpenNow(:final until) => (
        HorizontStatus.positive,
        l10n.infoOpenUntil(f.time(until)),
      ),
      ClosedNow(opensAt: final DateTime at) => (
        HorizontStatus.neutral,
        l10n.infoClosedOpensAt(f.timeRelativeTo(at, now)),
      ),
      _ => (HorizontStatus.neutral, s.season),
    };
    final address = s.address;
    final (lat, lon) = (s.lat, s.lon);
    final map = lat != null && lon != null
        ? Uri.https('www.openstreetmap.org', '/', {
            'mlat': '$lat',
            'mlon': '$lon',
          }).replace(fragment: 'map=18/$lat/$lon')
        : address == null
        ? null
        : Uri.https('www.openstreetmap.org', '/search', {'query': address});
    final target = CorrectionTarget(
      CorrectionType.hofladen,
      farmShopKey(s.name),
      s.name,
    );
    final body = Theme.of(context).textTheme.bodyMedium;
    return FoldRow(
      title: s.name,
      lines: [
        MetaText(
          [
            l10n.farmKind(s.kind.name),
            ?info?.ortsteil(s.ortsteil)?.name,
            if (s.isReported) l10n.reportedByUsers,
          ].join(horizontMetaSeparator),
        ),
        if (state != null) HorizontStatusLine(status, state),
        CorrectionNote(target: target),
      ],
      details: [
        if (s.products.isNotEmpty) Text(s.products.join(', '), style: body),
        if (s.hoursText case final String hours) Text(hours, style: body),
        if (map != null)
          ActionRow(
            label: address ?? l10n.mapOpen,
            detail: address == null ? null : l10n.mapOpen,
            symbol: HorizontSymbols.map,
            onTap: (_) => openLink(context, ref, map),
          )
        else if (address != null)
          MetaText(address),
        for (final (label, detail, url) in [
          (l10n.callAction, s.phone, s.phoneLink),
          (l10n.shopWebsite, s.website?.host, s.website),
          ('Instagram', null, s.instagram),
          ('Facebook', null, s.facebook),
        ])
          if (url != null)
            ActionRow(
              label: label,
              detail: detail,
              symbol: HorizontSymbols.openInNew,
              onTap: (_) => openLink(context, ref, url),
            ),
        CorrectionLink(target: target, reportId: s.reportId),
      ],
    );
  }
}

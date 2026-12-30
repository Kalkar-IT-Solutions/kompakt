import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/community/correction_sheet.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/farm_shops/farm_shop.dart';
import 'package:kalkar_kompakt/features/farm_shops/farm_shops_screen.dart';
import 'package:kalkar_kompakt/features/info/info_screen.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';
import 'package:kalkar_kompakt/features/local/local_info.dart';
import 'package:kalkar_kompakt/features/map/map_canvas.dart';
import 'package:kalkar_kompakt/features/map/map_points.dart';
import 'package:kalkar_kompakt/features/map/map_topics.dart';
import 'package:kalkar_kompakt/features/roads/road_work_entry.dart';
import 'package:kalkar_kompakt/features/roads/road_works.dart';
import 'package:kalkar_kompakt/features/transit/departures.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_sheet.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/theme/map_colors.dart';
import 'package:kalkar_kompakt/theme/surface.dart';
import 'package:material_ui/material_ui.dart';

/// Where the map opens: the chosen Ortsteil's bus stop, else the market
/// square of Kalkar; closer in for an Ortsteil.
final mapStartProvider = Provider<({double lat, double lon, double zoom})>((
  ref,
) {
  final stop = ref.watch(busStopProvider);
  final points = ref.watch(mapPointsProvider).value ?? const <MapPoint>[];
  for (final p in points) {
    if (p.kind == MapPointKind.stop && p.items.single == stop) {
      return (lat: p.lat, lon: p.lon, zoom: 14);
    }
  }
  return (lat: 51.7393, lon: 6.2925, zoom: 12.5);
});

/// The map of Kalkar and around, edge to edge; a pin opens its details.
/// One line of topics floats on it. Everything here is in the lists of the
/// app too, the map only shows where.
class MapScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final points = ref.watch(mapPointsProvider).value;
    final topic = ref.watch(mapTopicProvider);
    return Scaffold(
      body: Semantics(
        container: true,
        explicitChildNodes: true,
        label: l10n.mapTitle,
        child: Stack(
          children: [
            Positioned.fill(
              child: points == null
                  ? Center(
                      child: HorizontStatusLine(
                        HorizontStatus.neutral,
                        l10n.loading,
                      ),
                    )
                  : ref.watch(mapCanvasProvider)([
                      for (final p in points)
                        if (topic.kinds.contains(p.kind)) p,
                    ], (p) => showMapPointSheet(context, p)),
            ),
            // The clock stays readable over the map.
            PositionedDirectional(
              start: 0,
              end: 0,
              top: 0,
              height: MediaQuery.paddingOf(context).top,
              child: IgnorePointer(
                child: ColoredBox(
                  color: HorizontTheme.of(context).colors.bg
                      .withValues(alpha: 0.8),
                ),
              ),
            ),
            const PositionedDirectional(
              start: 0,
              end: 0,
              top: 0,
              child: SafeArea(bottom: false, child: _TopicBar()),
            ),
          ],
        ),
      ),
    );
  }
}

/// The button for all topics stays put, the usual ones scroll sideways
/// beside it. A topic from the sheet joins the line while it is on.
class _TopicBar extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final topic = ref.watch(mapTopicProvider);
    final notifier = ref.read(mapTopicProvider.notifier);
    return MediaQuery.withClampedTextScaling(
      // Larger, a single chip would fill the line.
      maxScaleFactor: 1.6,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: HzSpace.s12),
            child: _TopicChip(
              symbol: HorizontSymbols.tune,
              semanticLabel: l10n.mapTopics,
              onTap: () => _showTopicSheet(context),
            ),
          ),
          Expanded(
            child: ClipRect(
              clipper: const _BelowOpen(),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                padding: const EdgeInsets.symmetric(
                  horizontal: HzSpace.s8,
                  vertical: HzSpace.s12,
                ),
                child: Row(
                  spacing: HzSpace.s8,
                  children: [
                    for (final t in [
                      if (topic != MapTopic.overview &&
                          !MapTopic.quick.contains(topic))
                        topic,
                      ...MapTopic.quick,
                    ])
                      _TopicChip(
                        key: ValueKey(t),
                        symbol: t.symbol,
                        label: l10n.mapTopic(t.name),
                        isOn: t == topic,
                        onTap: () =>
                            notifier.show(t == topic ? MapTopic.overview : t),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cuts the scrolling chips off at the sides only: their shadow runs on
/// below the line.
class _BelowOpen extends CustomClipper<Rect> {
  const new();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width, size.height + HzSpace.s32);

  @override
  bool shouldReclip(_BelowOpen old) => false;
}

/// A chip on the map. On, it is tinted and ends in a cross that says how
/// to leave the topic again.
class _TopicChip extends StatefulWidget {
  const new({
    required this.symbol,
    required this.onTap,
    this.label,
    this.semanticLabel,
    this.isOn = false,
    super.key,
  });

  /// Null for the bus stop's own sign.
  final IconData? symbol;
  final String? label;
  final String? semanticLabel;
  final bool isOn;
  final VoidCallback onTap;

  @override
  State<_TopicChip> createState() => _TopicChipState();
}

class _TopicChipState extends State<_TopicChip> {
  @override
  void initState() {
    super.initState();
    if (widget.isOn) _showWhole();
  }

  @override
  void didUpdateWidget(_TopicChip old) {
    super.didUpdateWidget(old);
    if (widget.isOn && !old.isOn) _showWhole();
  }

  /// Scrolls the line until the chip in use is in full view.
  void _showWhole() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.5,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : HzMotion.base,
    );
  });

  @override
  Widget build(BuildContext context) {
    final _TopicChip(:symbol, :label, :semanticLabel, :isOn, :onTap) = widget;
    final c = HorizontTheme.of(context).colors;
    final ink = isOn ? c.accentText : c.text;
    return Semantics(
      button: true,
      selected: label == null ? null : isOn,
      label: semanticLabel,
      child: AppCard(
        radius: Radii.capsule,
        color: isOn ? Color.alphaBlend(c.accentTint, c.surface) : c.surface,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: HzSize.touch,
              minWidth: HzSize.touch,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: label == null ? 0 : HzSpace.s12,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  switch (symbol) {
                    null => const MapPin(kind: MapPointKind.stop, size: 20),
                    final s => ExcludeSemantics(
                      child: Icon(s, size: 20, color: ink),
                    ),
                  },
                  if (label case final String text) ...[
                    const SizedBox(width: HzSpace.s8),
                    Text(
                      text,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: ink),
                    ),
                  ],
                  if (isOn) ...[
                    const SizedBox(width: HzSpace.s4),
                    ExcludeSemantics(
                      child: Icon(HorizontSymbols.close, size: 16, color: ink),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _showTopicSheet(BuildContext context) =>
    showAppSheet(context, builder: (_) => const _TopicSheet());

/// Every topic with the number of its places; those without any are left
/// out. A choice closes the sheet.
class _TopicSheet extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = HorizontTheme.of(context).colors;
    final current = ref.watch(mapTopicProvider);
    final points = ref.watch(mapPointsProvider).value ?? const <MapPoint>[];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: HzSpace.s24),
          children: [
            RowInset(
              child: Semantics(
                header: true,
                child: Text(
                  l10n.mapTopics,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            const SizedBox(height: HzSpace.s8),
            SheetCard(
              rows: [
                for (final t in MapTopic.values)
                  if (points.where((p) => t.kinds.contains(p.kind)).length
                      case final int count when count > 0)
                    ListTile(
                      leading: switch (t.symbol) {
                        null => const MapPin(kind: MapPointKind.stop, size: 32),
                        final s => IconTile(s),
                      },
                      title: Text(l10n.mapTopic(t.name)),
                      subtitle: t == MapTopic.overview
                          ? MetaText(l10n.mapTopicOverviewDetail)
                          : null,
                      selected: t == current,
                      selectedColor: c.accentText,
                      selectedTileColor: Colors.transparent,
                      trailing: t == current
                          ? Icon(HorizontSymbols.check, color: c.accentText)
                          : t == MapTopic.overview
                          ? null
                          : MetaText('$count'),
                      onTap: () {
                        ref.read(mapTopicProvider.notifier).show(t);
                        Navigator.pop(context);
                      },
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The sign of one place on the map: what a shop sells, what a place to
/// eat is; null for the kind's own sign.
IconData? mapSymbolOf(MapPoint p) => switch (p.items.firstOrNull) {
  FarmShop(kind: FarmShopKind.supermarkt || FarmShopKind.dorfladen) =>
    HorizontSymbols.shoppingCart,
  FarmShop(kind: FarmShopKind.baeckerei) => HorizontSymbols.pretzel,
  FarmShop(kind: FarmShopKind.metzgerei) => HorizontSymbols.steak,
  FarmShop(kind: FarmShopKind.getraenkemarkt) => HorizontSymbols.liquor,
  FarmShop(:final products) when products.any((p) => p.contains('Pizza')) =>
    HorizontSymbols.localPizza,
  FarmShop(kind: FarmShopKind.cafe) => HorizontSymbols.localCafe,
  FarmShop(kind: FarmShopKind.imbiss) => HorizontSymbols.lunchDining,
  FarmShop(kind: FarmShopKind.kneipe || FarmShopKind.biergarten) =>
    HorizontSymbols.sportsBar,
  FarmShop(kind: FarmShopKind.eiscafe) => HorizontSymbols.icecream,
  Sight(:final description?) when description.contains('Pizza') =>
    HorizontSymbols.localPizza,
  Sight(:final String type) => _placeSymbols[type],
  _ => null,
};

/// Signs of everyday places by `type` (tool/seed/build_alltag.py).
const _placeSymbols = <String, IconData>{
  'school': HorizontSymbols.school,
  'kita': HorizontSymbols.childCare,
  'playground': HorizontSymbols.playground,
  'hospital': HorizontSymbols.localHospital,
  'doctor': HorizontSymbols.stethoscope,
  'dentist': HorizontSymbols.dentistry,
  'soccer': HorizontSymbols.sportsSoccer,
  'tennis': HorizontSymbols.sportsTennis,
  'shooting': HorizontSymbols.target,
  'equestrian': HorizontSymbols.horseshoe,
  'riding': HorizontSymbols.horseshoe,
  'golf': HorizontSymbols.golfCourse,
  'sailing': HorizontSymbols.sailing,
  'scuba_diving': HorizontSymbols.scubaDiving,
  'gymnastics': HorizontSymbols.sportsGymnastics,
  'kampfsport': HorizontSymbols.sportsMartialArts,
  'martial_arts': HorizontSymbols.sportsMartialArts,
  'swimming': HorizontSymbols.pool,
  'swim': HorizontSymbols.pool,
  'model_aerodrome': HorizontSymbols.flight,
  'sport': HorizontSymbols.fitnessCenter,
  'pharmacy': HorizontSymbols.localPharmacy,
  'atm': HorizontSymbols.localAtm,
  'bank': HorizontSymbols.accountBalance,
  'post': HorizontSymbols.localPostOffice,
  'postbox': HorizontSymbols.localPostOffice,
  'fuel': HorizontSymbols.localGasStation,
  'charging': HorizontSymbols.bolt,
  'carwash': HorizontSymbols.directionsCar,
  'toilets': HorizontSymbols.info,
  'townhall': HorizontSymbols.locationCity,
  'police': HorizontSymbols.shield,
  'recycling': HorizontSymbols.delete,
  'library': HorizontSymbols.localLibrary,
  'books': HorizontSymbols.menuBook,
  'community': HorizontSymbols.groups,
  'bike': HorizontSymbols.pedalBike,
  'park': HorizontSymbols.park,
  'boat': HorizontSymbols.waves,
  'pets': HorizontSymbols.pets,
  'vet': HorizontSymbols.pets,
  'picnic': HorizontSymbols.deck,
  'view': HorizontSymbols.landscape,
  'hotel': HorizontSymbols.hotel,
  'apartment': HorizontSymbols.cottage,
  'camping': HorizontSymbols.cabin,
  'hairdresser': HorizontSymbols.contentCut,
  'beauty': HorizontSymbols.spa,
  'clothes': HorizontSymbols.apparel,
  'optician': HorizontSymbols.eyeglasses,
  'hardware': HorizontSymbols.hardware,
  'florist': HorizontSymbols.localFlorist,
  'car': HorizontSymbols.carRepair,
  'phone': HorizontSymbols.devices,
  'restaurant': HorizontSymbols.restaurant,
  'cafe': HorizontSymbols.localCafe,
  'imbiss': HorizontSymbols.lunchDining,
  'kneipe': HorizontSymbols.sportsBar,
  'eiscafe': HorizontSymbols.icecream,
  'zoo': HorizontSymbols.pets,
  'nature': HorizontSymbols.forest,
  'theatre': HorizontSymbols.movie,
  'castle': HorizontSymbols.fort,
  'mill': HorizontSymbols.landscape,
  'monument': HorizontSymbols.fort,
  'museum': HorizontSymbols.image,
};

/// The pin of a kind: a round mark with the kind's sign, the colour only
/// as an addition (the sign and the label tell the kind).
class MapPin extends StatelessWidget {
  const new({
    required this.kind,
    this.size = 36,
    this.isClosed = false,
    this.symbol,
    super.key,
  });

  final MapPointKind kind;
  final double size;

  /// The sign of the one place (a bakery's pretzel) instead of the kind's.
  final IconData? symbol;

  /// Struck through and grey: a stop the buses skip for now.
  final bool isClosed;

  @override
  Widget build(BuildContext context) {
    final c = HorizontTheme.of(context).colors;
    final (Color fill, Color ink) = isClosed
        ? (c.sunken, c.textFaint)
        : switch (kind) {
            MapPointKind.farm => (c.positiveTint, c.positive),
            MapPointKind.shop => (c.sunken, c.text),
            MapPointKind.food => (c.sunken, c.text),
            MapPointKind.sport => (c.positiveTint, c.text),
            MapPointKind.kids => (c.infoTint, c.text),
            MapPointKind.health => (c.criticalTint, c.text),
            MapPointKind.everyday => (c.surface, c.text),
            MapPointKind.leisure => (c.positiveTint, c.positive),
            MapPointKind.stay => (c.accentTint, c.text),
            MapPointKind.market => (c.warningTint, c.warning),
            MapPointKind.event => (c.infoTint, c.info),
            MapPointKind.sight || MapPointKind.museum => (c.accentTint, c.text),
            MapPointKind.church => (c.surface, c.text),
            MapPointKind.stop => (MapColors.stopSign, MapColors.stopLetter),
            MapPointKind.closure => (c.criticalTint, c.critical),
          };
    final glyph = switch (kind) {
      _ when symbol != null => Icon(symbol),
      MapPointKind.farm => const Icon(HorizontSymbols.basketWoven),
      MapPointKind.shop => const Icon(HorizontSymbols.storefront),
      MapPointKind.food => const Icon(HorizontSymbols.restaurant),
      MapPointKind.sport => const Icon(HorizontSymbols.sportsSoccer),
      MapPointKind.kids => const Icon(HorizontSymbols.childCare),
      MapPointKind.health => const Icon(HorizontSymbols.healthAndSafety),
      MapPointKind.everyday => const Icon(HorizontSymbols.locationCity),
      MapPointKind.leisure => const Icon(HorizontSymbols.park),
      MapPointKind.stay => const Icon(HorizontSymbols.hotel),
      MapPointKind.market => const Icon(HorizontSymbols.grain),
      MapPointKind.event => const Icon(HorizontSymbols.calendarToday),
      MapPointKind.sight => const Icon(HorizontSymbols.fort),
      MapPointKind.museum => const Icon(HorizontSymbols.image),
      MapPointKind.church => _Cross(color: ink, size: size * 0.5),
      MapPointKind.stop => const Text('H'),
      MapPointKind.closure => const Icon(HorizontSymbols.construction),
    };
    final pin = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: c.lineStrong),
      ),
      alignment: Alignment.center,
      child: IconTheme(
        data: IconThemeData(color: ink, size: size * 0.55),
        child: DefaultTextStyle(
          style: TextStyle(
            color: ink,
            fontSize: size * 0.5,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
          child: ExcludeSemantics(child: glyph),
        ),
      ),
    );
    if (!isClosed) return pin;
    return Stack(
      alignment: Alignment.center,
      children: [
        pin,
        Transform.rotate(
          angle: -0.785,
          child: Container(width: size, height: 3, color: c.critical),
        ),
      ],
    );
  }
}

/// A Latin cross, drawn: as a character iOS shows a purple emoji.
class _Cross extends StatelessWidget {
  const new({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bar = size * 0.18;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          Positioned(
            left: (size - bar) / 2,
            top: 0,
            bottom: 0,
            width: bar,
            child: ColoredBox(color: color),
          ),
          Positioned(
            left: size * 0.18,
            right: size * 0.18,
            top: size * 0.26,
            height: bar,
            child: ColoredBox(color: color),
          ),
        ],
      ),
    );
  }
}

Future<void> showMapPointSheet(BuildContext context, MapPoint point) =>
    showAppSheet(context, builder: (_) => _PointSheet(point: point));

class _PointSheet extends StatelessWidget {
  const new({required this.point});

  final MapPoint point;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return OpenFolds(
      isOpen: point.items.length == 1,
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: HzSpace.s24),
            children: [
              RowInset(child: Kennung(l10n.mapKind(point.kind.name))),
              const SizedBox(height: HzSpace.s8),
              SheetCard(
                rows: [
                  for (final item in point.items)
                    switch (item) {
                      final FarmShop s => FarmShopRow(shop: s),
                      final TownEvent e => EventRow(event: e, withDay: true),
                      final RoadWork w => RoadWorkEntry(work: w),
                      final Market m => MarketRow(m),
                      final Church ch => RowInset(
                        child: FactRow(
                          fact: Fact(
                            term: ch.name,
                            value: ch.address ?? ch.name,
                          ),
                        ),
                      ),
                      final BusStop s => RowInset(
                        vertical: HzSpace.s12,
                        child: _StopDepartures(stop: s),
                      ),
                      final Sight s => RowInset(child: _SightView(sight: s)),
                      _ => const SizedBox.shrink(),
                    },
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SightView extends ConsumerWidget {
  const new({required this.sight});

  final Sight sight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = HorizontTheme.of(context);
    final s = sight;
    final website = s.website;
    final target = s.correctionTarget;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: HzSpace.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  s.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              // Places from OSM can be reported as gone or wrong.
              if (target != null) CorrectionButton(target: target),
            ],
          ),
          if (s.descriptionIn(l10n.localeName) case final String d) ...[
            const SizedBox(height: HzSpace.s4),
            Text(d, style: Theme.of(context).textTheme.bodyLarge),
          ],
          if (s.hoursText case final String h) ...[
            const SizedBox(height: HzSpace.s4),
            Text(h, style: Theme.of(context).textTheme.bodyMedium),
          ],
          if (s.address ?? s.town case final String where)
            Text(
              where,
              style: horizontTextStyle(HzType.callout, theme.colors.textMuted),
            ),
          if (website != null) ...[
            const SizedBox(height: HzSpace.s8),
            TextButton.icon(
              onPressed: () => openLink(context, ref, website),
              icon: const Icon(HorizontSymbols.openInNew),
              label: Text(l10n.openLink),
            ),
          ],
          if (target != null) CorrectionNote(target: target),
        ],
      ),
    );
  }
}

/// The next buses at a stop on the map, asked when the sheet opens.
class _StopDepartures extends ConsumerStatefulWidget {
  const new({required this.stop});

  final BusStop stop;

  @override
  ConsumerState<_StopDepartures> createState() => _StopDeparturesState();
}

class _StopDeparturesState extends ConsumerState<_StopDepartures> {
  late final StopClosure? _closure = closureOf(
    widget.stop,
    CalendarDate.of(ref.read(clockProvider).now()),
  );

  late final Future<StopBoard?> _board = ref
      .read(departuresRepositoryProvider)
      .next(_closure?.replacement ?? widget.stop)
      .then(
        (r) => switch (r) {
          Ok(:final value) => value,
          Err() => null,
        },
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = HorizontTheme.of(context);
    return FutureBuilder<StopBoard?>(
      future: _board,
      builder: (context, snapshot) {
        final board = snapshot.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.stop.name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: HzSpace.s4),
            if (_closure case final StopClosure c) ...[
              HorizontStatusLine(
                HorizontStatus.warning,
                l10n.departuresMoved(
                  widget.stop.name,
                  formatsFor(Localizations.localeOf(context).toString())
                      .shortDate(c.until),
                  c.replacement.name,
                ),
              ),
              const SizedBox(height: HzSpace.s8),
              Kennung(l10n.departuresTitle(c.replacement.name)),
            ],
            if (board != null)
              for (final n in board.notices) LinkRow(link: n),
            if (snapshot.connectionState != ConnectionState.done)
              HorizontStatusLine(HorizontStatus.neutral, l10n.loading)
            else if (board == null)
              HorizontStatusLine(HorizontStatus.warning, l10n.departuresNone)
            else
              for (final d in board.departures.take(5))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: HzSpace.s2),
                  child: Text(
                    '${TimeOfDay.fromDateTime(d.planned).format(context)}  '
                    '${d.line} → ${d.destination}',
                    style: theme.data,
                  ),
                ),
          ],
        );
      },
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/events/events_providers.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/farm_shops/farm_shop.dart';
import 'package:kalkar_kompakt/features/home/home_tile.dart';
import 'package:kalkar_kompakt/features/info/info_repository.dart';
import 'package:kalkar_kompakt/features/info/info_screen.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/roads/road_works.dart';
import 'package:kalkar_kompakt/features/today/today_screen.dart';
import 'package:kalkar_kompakt/features/today/today_words.dart';
import 'package:kalkar_kompakt/features/warnings/warning.dart';
import 'package:kalkar_kompakt/features/warnings/warnings_notifier.dart';
import 'package:kalkar_kompakt/features/waste/waste_providers.dart';
import 'package:kalkar_kompakt/features/water_level/water_level_notifier.dart';
import 'package:kalkar_kompakt/features/weather/weather_notifier.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/areas.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:kalkar_kompakt/shell/ortsteil_button.dart';
import 'package:material_ui/material_ui.dart';

Formats _formats(BuildContext context) =>
    formatsFor(Localizations.localeOf(context).toString());

/// The start page: active warnings and closures first, then six tiles,
/// each with the one value people look for.
class HomeScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(clockProvider).now();
    return DestinationPage(
      isHome: true,
      kennung: _formats(context).weekday(now),
      title: l10n.appTitle,
      belowTitle: const Padding(
        padding: EdgeInsets.only(top: HzSpace.s8),
        child: OrtsteilButton(),
      ),
      onRefresh: () => refreshLiveSources(ref),
      slivers: [
        const SliverToBoxAdapter(child: _ActiveWarnings()),
        const SliverToBoxAdapter(child: _ActiveClosures()),
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: HzSpace.s16),
            child: HomeTileGrid(
              tiles: [
                _WeatherTile(),
                _WasteTile(),
                _EventsTile(),
                _ShoppingTile(),
                _FoodTile(),
                _InfoTile(),
              ],
            ),
          ),
        ),
        // Whose app this is not stands in sight from the first page on.
        SliverToBoxAdapter(child: SourceNote(l10n.homeNotOfficial)),
      ],
    );
  }
}

/// Warnings in force, above everything else: severity and headline on the
/// state's tint; tapping one opens the weather page with all details.
class _ActiveWarnings extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warnings = ref.watch(warningsProvider).value?.value ?? const [];
    if (warnings.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: HzSpace.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final w in warnings.take(3)) _WarningHint(warning: w)],
      ),
    );
  }
}

/// Closures in Kalkar (or the chosen Ortsteil) right now, like the
/// warnings: one line on the warning tint that opens the roads page.
class _ActiveClosures extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ortsteil = ref.watch(currentOrtsteilProvider);
    final community = ref.watch(communityProvider).value;
    final works = [
      ...?community?.roadWorks,
      ...?ref.watch(roadsProvider).value?.value.works,
    ];
    final here = [
      for (final w in works)
        if (w.isClosure &&
            !w.isPlanned &&
            w.isInTown &&
            (ortsteil == null || w.ortsteile.contains(ortsteil.id)) &&
            !(community?.isInactive(CorrectionType.roadwork, roadWorkKey(w)) ??
                false))
          w,
    ];
    if (here.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: HzSpace.s8),
      child: HorizontNotice(
        HorizontStatus.warning,
        onTap: () => openArea(context, AppRoutes.roads),
        child: _NoticeText(
          head: l10n.homeClosures(here.length, ortsteil?.name ?? 'Kalkar'),
          body: here.map((w) => w.title).join(horizontMetaSeparator),
        ),
      ),
    );
  }
}

class _WarningHint extends StatelessWidget {
  const new({required this.warning});

  final Warning warning;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = warningStatus(warning.severity);
    return Padding(
      padding: const EdgeInsets.only(bottom: HzSpace.s8),
      child: HorizontNotice(
        status,
        onTap: () => openArea(context, AppRoutes.weather),
        child: _NoticeText(
          head: l10n.warningSeverity(warning.severity.name),
          body: warning.headlineIn(l10n.localeName),
        ),
      ),
    );
  }
}

/// The words of a note on the start page: what kind (in the state's word)
/// over what it is about.
class _NoticeText extends StatelessWidget {
  const new({required this.head, required this.body});

  final String head;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(head),
        const SizedBox(height: HzSpace.s2),
        Text(body, style: Theme.of(context).textTheme.bodyLarge),
      ],
    );
  }
}

class _WeatherTile extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final f = _formats(context);
    final warnings = ref.watch(warningsProvider).value?.value ?? const [];
    final weather = ref.watch(weatherProvider).value?.value;
    final rees = ref.watch(waterLevelProvider).value?.value.firstOrNull;
    final temperature = weather?.temperatureCelsius;
    return HomeTile(
      area: AppArea.weather,
      value: weather == null
          ? null
          : temperature == null
          ? l10n.noValue
          : f.celsius(temperature),
      text: weather == null
          ? null
          : l10n.weatherCondition(weather.condition.name),
      note: rees == null
          ? null
          : l10n.homeRhine(
              f.cm(rees.levelCm),
              l10n.gaugeState(rees.level.name),
            ),
      status: warnings.isEmpty
          ? null
          : HorizontStatusLine(
              HorizontStatus.critical,
              l10n.homeWarnings(warnings.length),
            ),
    );
  }
}

class _WasteTile extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(wasteSettingsProvider).value;
    final pickups = ref.watch(upcomingPickupsProvider).value;
    final today = CalendarDate.of(ref.watch(clockProvider).now());
    final next = pickups?.firstOrNull;
    if (settings != null && settings.districtId == null) {
      return HomeTile(area: AppArea.waste, text: l10n.todayNoDistrict);
    }
    if (next == null) {
      return HomeTile(
        area: AppArea.waste,
        text: pickups == null ? null : l10n.loadingNothing,
      );
    }
    return HomeTile(
      area: AppArea.waste,
      value: l10n.daysUntil(next.date.daysSince(today)),
      text: next.types.map((t) => t.nameIn(l10n.localeName)).join(', '),
      note: _formats(context).shortDate(next.date),
    );
  }
}

class _EventsTile extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final events = ref.watch(upcomingEventsProvider).value;
    final ortsteil = ref.watch(currentOrtsteilProvider);
    final today = CalendarDate.of(ref.watch(clockProvider).now());
    // What starts today or later; running exhibitions only when nothing
    // else is ahead.
    final starting = events?.where((e) => !e.day.isBefore(today)).toList();
    // The chosen Ortsteil first, within the next four weeks; otherwise the
    // whole town.
    final local = ortsteil == null
        ? null
        : starting
              ?.where(
                (e) =>
                    e.ortsteile.contains(ortsteil.id) &&
                    e.day.daysSince(today) < 28,
              )
              .firstOrNull;
    final next = local ?? starting?.firstOrNull ?? events?.firstOrNull;
    if (next == null) {
      return HomeTile(
        area: AppArea.events,
        text: events == null ? null : l10n.todayNoEvent,
      );
    }
    return HomeTile(
      area: AppArea.events,
      text: next.title,
      note: eventWhen(context, next),
    );
  }
}

class _InfoTile extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final info = ref.watch(townInfoProvider).value;
    final hours = info?.sections
        .where((s) => s.hours != null)
        .firstOrNull
        ?.hours;
    return HomeTile(
      area: AppArea.info,
      text: info == null ? null : l10n.homeRathaus,
      status: hours == null ? null : OpenNowLine(hours: hours),
    );
  }
}

/// How many farm shops (in the chosen Ortsteil, else in Kalkar) are open
/// now.
class _ShoppingTile extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(clockProvider).now();
    final ortsteil = ref.watch(currentOrtsteilProvider);
    final all = ref.watch(farmShopsProvider).value;
    final shops = [
      for (final s in all ?? const <FarmShop>[])
        if (ortsteil == null
            ? s.ortsteil != 'umgebung'
            : s.ortsteil == ortsteil.id)
          s,
    ];
    return HomeTile(
      area: AppArea.shopping,
      text: all == null ? null : l10n.homeFarmShops(shops.length),
      status: shops.isEmpty
          ? null
          : _OpenCount(shops.where((s) => s.isOpenAt(now)).length),
    );
  }
}

/// The places to eat and drink in the chosen Ortsteil (or all of Kalkar)
/// and how many are open now.
class _FoodTile extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(clockProvider).now();
    final ortsteil = ref.watch(currentOrtsteilProvider);
    final all = ref.watch(foodPlacesProvider).value;
    final here = [
      for (final p in all ?? const <FarmShop>[])
        if (ortsteil == null || p.ortsteil == ortsteil.id) p,
    ];
    return HomeTile(
      area: AppArea.food,
      text: all == null ? null : l10n.homeFood(here.length),
      status: here.isEmpty
          ? null
          : _OpenCount(here.where((p) => p.isOpenAt(now)).length),
    );
  }
}

class _OpenCount extends StatelessWidget {
  const new(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => HorizontStatusLine(
    count > 0 ? HorizontStatus.positive : HorizontStatus.neutral,
    AppLocalizations.of(context).homeFarmShopsOpen(count),
  );
}

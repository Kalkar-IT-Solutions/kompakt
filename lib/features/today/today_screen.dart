import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/features/partners/partner_slot_view.dart';
import 'package:kalkar_kompakt/features/partners/partners.dart';
import 'package:kalkar_kompakt/features/pollen/pollen_forecast.dart';
import 'package:kalkar_kompakt/features/pollen/pollen_repository.dart';
import 'package:kalkar_kompakt/features/today/today_entries.dart';
import 'package:kalkar_kompakt/features/today/today_section.dart';
import 'package:kalkar_kompakt/features/warnings/warning.dart';
import 'package:kalkar_kompakt/features/warnings/warnings_notifier.dart';
import 'package:kalkar_kompakt/features/water_level/gauge_reading.dart';
import 'package:kalkar_kompakt/features/water_level/water_level_notifier.dart';
import 'package:kalkar_kompakt/features/weather/forecast.dart';
import 'package:kalkar_kompakt/features/weather/niederrhein.dart';
import 'package:kalkar_kompakt/features/weather/weather.dart';
import 'package:kalkar_kompakt/features/weather/weather_notifier.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:material_ui/material_ui.dart';

/// Weather and the Rhine: warnings, weather, water levels and pollen, each
/// with its own state, so one silent source never blanks the others.
/// Asks every live source again; the start page and this page share it.
Future<void> refreshLiveSources(WidgetRef ref) => Future.wait([
  ref.read(warningsProvider.notifier).refresh(),
  ref.read(weatherProvider.notifier).refresh(),
  ref.read(forecastProvider.notifier).refresh(),
  ref.read(waterLevelProvider.notifier).refresh(),
  ref.read(pollenProvider.notifier).refresh(),
]);

class TodayScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(clockProvider).now();
    return DestinationPage(
      kennung: l10n.weatherPlace,
      title: l10n.navWeather,
      onRefresh: () => refreshLiveSources(ref),
      slivers: [
        SliverSections(
          children: [
            _WarningsSection(now: now),
            _WeatherSection(now: now),
            _WaterLevelSection(now: now),
            _PollenSection(now: now),
            const NiederrheinLink(),
            const PartnerSlotView(PartnerSlot.weather),
          ],
        ),
      ],
    );
  }
}

class _WarningsSection extends ConsumerWidget {
  const new({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return TodaySection<List<Warning>>(
      title: l10n.warningsTitle,
      reading: ref.watch(warningsProvider),
      unavailable: l10n.warningsUnavailable,
      onRetry: () => ref.invalidate(warningsProvider),
      children: (warnings) => [
        if (warnings.isEmpty)
          HorizontStatusLine(HorizontStatus.positive, l10n.warningsNone)
        else
          RowCard(
            rows: [
              for (final w in warnings)
                RowInset(
                  vertical: HzSpace.s12,
                  child: WarningEntry(warning: w, now: now),
                ),
            ],
          ),
      ],
    );
  }
}

class _WeatherSection extends ConsumerWidget {
  const new({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // The forecast stays away while it loads or when it fails.
    final forecast = ref.watch(forecastProvider).value?.value;
    return TodaySection<Weather>(
      title: l10n.weatherTitle,
      reading: ref.watch(weatherProvider),
      unavailable: l10n.weatherUnavailable,
      onRetry: () => ref.invalidate(weatherProvider),
      children: (weather) => [
        WeatherNow(weather: weather),
        if (forecast != null) ForecastHours(forecast: forecast, now: now),
        if (forecast != null) ForecastDays(forecast: forecast, now: now),
        WeatherDetails(weather: weather, now: now),
      ],
    );
  }
}

class _WaterLevelSection extends ConsumerWidget {
  const new({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return TodaySection<List<GaugeReading>>(
      title: l10n.waterLevelTitle,
      reading: ref.watch(waterLevelProvider),
      unavailable: l10n.waterLevelUnavailable,
      onRetry: () => ref.invalidate(waterLevelProvider),
      children: (readings) => [
        RowCard(
          rows: [
            for (final r in readings)
              RowInset(
                vertical: HzSpace.s12,
                child: GaugeEntry(reading: r, now: now),
              ),
          ],
        ),
      ],
    );
  }
}

class _PollenSection extends ConsumerWidget {
  const new({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return TodaySection<PollenForecast>(
      title: l10n.pollenTitle,
      reading: ref.watch(pollenProvider),
      unavailable: l10n.pollenUnavailable,
      onRetry: () => ref.invalidate(pollenProvider),
      children: (forecast) => [PollenEntry(forecast: forecast, now: now)],
    );
  }
}

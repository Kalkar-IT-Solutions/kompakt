import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/features/pollen/pollen_forecast.dart';
import 'package:kalkar_kompakt/features/today/today_words.dart';
import 'package:kalkar_kompakt/features/warnings/warning.dart';
import 'package:kalkar_kompakt/features/water_level/gauge_reading.dart';
import 'package:kalkar_kompakt/features/weather/forecast.dart';
import 'package:kalkar_kompakt/features/weather/weather.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/theme/app_symbols.dart';
import 'package:kalkar_kompakt/theme/surface.dart';
import 'package:material_ui/material_ui.dart';

Formats _formats(BuildContext context) =>
    formatsFor(Localizations.localeOf(context).toString());

/// The current weather at a glance: sign, temperature, the sky in words.
class WeatherNow extends StatelessWidget {
  const new({required this.weather, super.key});

  final Weather weather;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = HorizontTheme.of(context);
    final t = weather.temperatureCelsius;
    return MergeSemantics(
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: HzSpace.s12,
        children: [
          ExcludeSemantics(
            child: Icon(
              AppSymbols.weather(weather.condition),
              size: 40,
              color: theme.colors.accentText,
            ),
          ),
          Text(
            t == null ? l10n.noValue : _formats(context).celsius(t),
            style: horizontTextStyle(HzType.title1, theme.colors.text),
          ),
          Text(
            l10n.weatherCondition(weather.condition.name),
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: theme.colors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Wind, gusts, rain, humidity and the station, behind one line.
class WeatherDetails extends StatelessWidget {
  const new({required this.weather, required this.now, super.key});

  final Weather weather;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final f = _formats(context);
    String or(double? v, String Function(double) format) =>
        v == null ? l10n.noValue : format(v);
    final direction = weather.windDirectionDegrees;
    final wind = weather.windSpeedKmh == null
        ? l10n.noValue
        : [
            f.kmh(weather.windSpeedKmh!),
            if (direction != null)
              l10n.compass(CompassPoint.fromDegrees(direction).name),
          ].join(' ');
    return Fold(
      title: l10n.detailsTitle,
      brief: '${l10n.weatherWind} $wind',
      rows: [
        for (final (label, value) in [
          (l10n.weatherWind, wind),
          (l10n.weatherGusts, or(weather.windGustKmh, f.kmh)),
          (
            l10n.weatherPrecipitation,
            or(weather.precipitationLastHourMm, f.mm),
          ),
          (
            l10n.weatherHumidity,
            or(weather.relativeHumidityPercent, f.percent),
          ),
        ])
          ValueRow(label: label, value: value),
        MetaText(
          l10n.weatherStation(
            weather.stationName,
            f.timeRelativeTo(weather.observedAt, now),
          ),
          padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
        ),
      ],
    );
  }
}

/// A term at the start and its value at the end of a line.
class ValueRow extends StatelessWidget {
  const new({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: HzSpace.s12,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyLarge),
          Text(value, style: HorizontTheme.of(context).data),
        ],
      ),
    ),
  );
}

/// One Rhine gauge: name and place on the river, the level and its
/// classification at the end of the line.
class GaugeEntry extends StatelessWidget {
  const new({required this.reading, required this.now, super.key});

  final GaugeReading reading;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final f = _formats(context);
    final texts = Theme.of(context).textTheme;
    final km = reading.riverKm;
    final time = f.timeRelativeTo(reading.measuredAt, now);
    return MergeSemantics(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.gaugeStation(reading.station.name),
                  style: texts.bodyLarge,
                ),
                MetaText(km == null ? time : l10n.gaugeMeta(f.km(km), time)),
              ],
            ),
          ),
          const SizedBox(width: HzSpace.s8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(f.cm(reading.levelCm), style: texts.titleSmall),
              const SizedBox(height: HzSpace.s2),
              if (reading.level == GaugeLevel.normal)
                MetaText(l10n.gaugeState(reading.level.name))
              else
                HorizontBadge(
                  gaugeStatus(reading.level),
                  label: l10n.gaugeState(reading.level.name),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One NINA warning: severity as a badge, the headline, issuer and time.
class WarningEntry extends StatelessWidget {
  const new({required this.warning, required this.now, super.key});

  final Warning warning;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final f = _formats(context);
    final sentAt = warning.sentAt;
    final time = sentAt == null ? '' : f.timeRelativeTo(sentAt, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HorizontBadge(
          warningStatus(warning.severity),
          label: l10n.warningSeverity(warning.severity.name),
        ),
        const SizedBox(height: HzSpace.s8),
        Text(
          warning.headlineIn(l10n.localeName),
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: HzSpace.s4),
        MetaText(
          [
            warning.provider,
            time,
          ].where((s) => s.isNotEmpty).join(horizontMetaSeparator),
        ),
      ],
    );
  }
}

/// Today's pollen: the calm line, or each noticeable kind with its level
/// behind the strongest one.
class PollenEntry extends StatelessWidget {
  const new({required this.forecast, required this.now, super.key});

  final PollenForecast forecast;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final flying = forecast.noticeableToday;
    if (flying.isEmpty) {
      return HorizontStatusLine(HorizontStatus.positive, l10n.pollenNone);
    }
    final issuedAt = forecast.issuedAt;
    return RowCard(
      rows: [
        for (final (type, level) in flying)
          RowInset(
            vertical: HzSpace.s12,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: HzSpace.s12,
              children: [
                Text(
                  l10n.pollenType(type.name),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                HorizontBadge(
                  pollenStatus(level),
                  label: l10n.pollenLevel(level.name),
                ),
              ],
            ),
          ),
        RowInset(
          vertical: HzSpace.s8,
          child: MetaText(
            l10n.pollenMeta(
              forecast.regionName,
              issuedAt == null
                  ? ''
                  : _formats(context).timeRelativeTo(issuedAt, now),
            ),
          ),
        ),
      ],
    );
  }
}

/// Every third hour of the next twelve, side by side; scrolls when the
/// text is too large for the width.
class ForecastHours extends StatelessWidget {
  const new({required this.forecast, required this.now, super.key});

  final Forecast forecast;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final f = _formats(context);
    final theme = HorizontTheme.of(context);
    final hours = forecast.nextHours(now);
    if (hours.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: HzSpace.s12),
      child: Semantics(
        container: true,
        label: l10n.forecastHours,
        child: AppCard(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: Padding(
                  padding: const EdgeInsets.all(HzSpace.s12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final h in hours)
                        MergeSemantics(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: HzSpace.s4,
                            ),
                            child: Column(
                              children: [
                                MetaText(f.time(h.at)),
                                const SizedBox(height: HzSpace.s4),
                                Icon(
                                  AppSymbols.weather(h.condition),
                                  size: HzIconSize.tab,
                                  color: theme.colors.textMuted,
                                  semanticLabel: l10n.weatherCondition(
                                    h.condition.name,
                                  ),
                                ),
                                const SizedBox(height: HzSpace.s4),
                                Text(
                                  switch (h.temperatureCelsius) {
                                    final double t => f.degrees(t),
                                    null => l10n.noValue,
                                  },
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                if (h.precipitationProbability
                                    case final double p)
                                  Semantics(
                                    label: l10n.forecastRain(f.percent(p)),
                                    excludeSemantics: true,
                                    child: MetaText(f.percent(p)),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The next days behind tomorrow's range.
class ForecastDays extends StatelessWidget {
  const new({required this.forecast, required this.now, super.key});

  final Forecast forecast;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final f = _formats(context);
    final theme = HorizontTheme.of(context);
    final days = forecast.days(CalendarDate.of(now));
    if (days.isEmpty) return const SizedBox.shrink();
    String range(ForecastDay d) => switch ((d.minCelsius, d.maxCelsius)) {
      (final double lo, final double hi) =>
        '${f.degrees(lo)} / ${f.degrees(hi)}',
      _ => l10n.noValue,
    };
    return Fold(
      title: l10n.forecastDays,
      brief: range(days.first),
      rows: [
        for (final d in days)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          f.shortDate(d.day),
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        if (d.maxPrecipitationProbability case final double p
                            when p >= 20)
                          MetaText(
                            l10n.forecastRain(f.percent(p)),
                            padding: const EdgeInsetsDirectional.only(
                              end: HzSpace.s12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    AppSymbols.weather(d.condition),
                    size: HzIconSize.bar,
                    color: theme.colors.textMuted,
                    semanticLabel: l10n.weatherCondition(d.condition.name),
                  ),
                  const SizedBox(width: HzSpace.s12),
                  Text(range(d), style: theme.data),
                ],
              ),
            ),
          ),
        MetaText(
          l10n.forecastSource,
          padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
        ),
      ],
    );
  }
}

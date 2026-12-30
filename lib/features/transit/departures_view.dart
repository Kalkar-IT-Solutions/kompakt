import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/info/info_screen.dart';
import 'package:kalkar_kompakt/features/today/today_words.dart';
import 'package:kalkar_kompakt/features/transit/departures.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:material_ui/material_ui.dart';

/// The next buses at the Ortsteil's stop, behind its name. Asked only once
/// it is opened: VRR's service is not ours to load for nothing.
class DeparturesView extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final stop = ref.watch(busStopProvider);
    if (stop == null) return const SizedBox.shrink();
    final today = CalendarDate.of(ref.watch(clockProvider).now());
    final closure = closureOf(stop, today);
    return Fold(
      title: l10n.departuresHead,
      brief: closure?.replacement.name ?? stop.name,
      rows: [_Board(stop: stop, closure: closure)],
    );
  }
}

/// Time in mono, line and destination, delay or cancellation in words; the
/// association's notices as links; the source with a refresh.
class _Board extends ConsumerWidget {
  const new({required this.stop, required this.closure});

  final BusStop stop;
  final StopClosure? closure;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final board = ref.watch(stopBoardProvider);
    void refresh() => ref.invalidate(stopBoardProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (closure case final StopClosure closure)
          _Line(
            text: l10n.departuresMoved(
              stop.name,
              f.shortDate(closure.until),
              closure.replacement.name,
            ),
            status: HorizontStatus.warning,
          ),
        ...switch (board) {
          AsyncData(:final StopBoard value) => [
            if (value.isPlanOnly) ...[
              _Line(
                text: l10n.departuresPlanOnly,
                status: HorizontStatus.warning,
              ),
            ],
            if (value.departures.isEmpty) ...[_Line(text: l10n.departuresNone)],
            for (final d in value.departures) _DepartureRow(departure: d),
            for (final n in value.notices) LinkRow(link: n),
            _Source(
              text: value.isPlanOnly
                  ? l10n.departuresPlanSource
                  : l10n.departuresSource(f.time(value.fetchedAt)),
              onRefresh: refresh,
            ),
          ],
          AsyncError(error: final FetchFailure failure) => [
            _Line(
              text: l10n.departuresUnavailable(failureText(failure, l10n)),
              status: HorizontStatus.warning,
            ),
            TextButton(onPressed: refresh, child: Text(l10n.retry)),
          ],
          _ => [_Line(text: l10n.loading)],
        },
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const new({required this.text, this.status = HorizontStatus.neutral});

  final String text;
  final HorizontStatus status;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
    child: HorizontStatusLine(status, text),
  );
}

/// `06:37` in mono, then `48 → Kalkar Am Bollwerk`; a delay or a
/// cancellation follows the time in words, not in colour alone.
class _DepartureRow extends ConsumerWidget {
  const new({required this.departure});

  final Departure departure;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = HorizontTheme.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final d = departure;
    final today = CalendarDate.of(ref.watch(clockProvider).now());
    final day = CalendarDate.of(d.planned);
    final delay = d.delayMinutes;
    final when = [
      if (day != today) f.shortDate(day),
      f.time(d.planned),
    ].join(horizontMetaSeparator);
    final note = d.isCancelled
        ? l10n.departuresCancelled
        : delay != null && delay > 0
        ? l10n.departuresLate(delay)
        : null;
    return Semantics(
      container: true,
      label: [
        when,
        l10n.departuresLine(d.line, d.destination),
        ?note,
      ].join(', '),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  text: when,
                  style: d.isCancelled
                      ? const TextStyle(decoration: TextDecoration.lineThrough)
                      : null,
                  children: [
                    if (note != null)
                      TextSpan(
                        text: '$horizontMetaSeparator$note',
                        style: TextStyle(
                          color: theme.colors.accentText,
                          decoration: TextDecoration.none,
                        ),
                      ),
                  ],
                ),
                style: theme.data,
              ),
              const SizedBox(height: HzSpace.s2),
              Text(
                '${d.line} → ${d.destination}',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// VRR's terms ask for the source, a link and "no guarantee".
class _Source extends ConsumerWidget {
  const new({required this.text, required this.onRefresh});

  final String text;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = HorizontTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: HzSpace.s4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: HzSpace.s8,
        children: [
          Semantics(
            link: true,
            child: InkWell(
              onTap: () => openLink(context, ref, Uri.https('www.vrr.de')),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: HzSpace.s8),
                child: Text(
                  text,
                  style: horizontTextStyle(
                    HzType.callout,
                    theme.colors.textMuted,
                  ),
                ),
              ),
            ),
          ),
          TextButton(onPressed: onRefresh, child: Text(l10n.departuresRefresh)),
        ],
      ),
    );
  }
}

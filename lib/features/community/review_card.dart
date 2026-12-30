import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/community/flag_sheet.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/local/vereine_screen.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/theme/surface.dart';
import 'package:material_ui/material_ui.dart';

/// "Is this right?" for a report someone else sent, with the answers. One
/// per visit; leaves no trace when there is nothing to ask.
class ReviewCard extends ConsumerWidget {
  const new({this.isRoads = false, super.key});

  /// Closures (roads section) instead of events and clubs (events page).
  final bool isRoads;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = isRoads
        ? ref.watch(roadReviewProvider).value
        : ref.watch(eventReviewProvider).value;
    void answer({bool? confirms}) => isRoads
        ? ref.read(roadReviewProvider.notifier).answer(confirms: confirms)
        : ref.read(eventReviewProvider.notifier).answer(confirms: confirms);
    return switch (state) {
      AskReview(:final report)
          when ref.watch(isReportHiddenProvider(report.id)) =>
        const SizedBox.shrink(),
      AskReview(:final report) => Padding(
        padding: const EdgeInsets.only(top: HzSpace.s16),
        child: AppCard(
          child: Padding(
            padding: const EdgeInsets.all(HzSpace.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Kennung(
                  '${l10n.reviewQuestion}$horizontMetaSeparator'
                  '${l10n.reviewKind(report.kind.name)}',
                ),
                const SizedBox(height: HzSpace.s8),
                _Summary(report: report),
                const SizedBox(height: HzSpace.s8),
                Text(
                  l10n.reviewHint,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: HorizontTheme.of(context).colors.textMuted,
                  ),
                ),
                const SizedBox(height: HzSpace.s12),
                Wrap(
                  spacing: HzSpace.s8,
                  runSpacing: HzSpace.s8,
                  children: [
                    FilledButton.tonal(
                      onPressed: () => answer(confirms: true),
                      child: Text(l10n.reviewYes),
                    ),
                    OutlinedButton(
                      onPressed: () => answer(confirms: false),
                      child: Text(l10n.reviewNo),
                    ),
                    TextButton(
                      onPressed: answer,
                      child: Text(l10n.reviewUnsure),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: HorizontTheme.of(context)
                            .colors
                            .textMuted,
                      ),
                      onPressed: () => showFlagSheet(
                        context,
                        report.id,
                        l10n.reviewKind(report.kind.name),
                      ),
                      child: Text(l10n.flagAction),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      ThankedReview() => Padding(
        padding: const EdgeInsets.only(top: HzSpace.s16),
        child: Semantics(
          liveRegion: true,
          child: HorizontStatusLine(HorizontStatus.positive, l10n.reviewThanks),
        ),
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

/// What was reported, in the shape of the list it would join.
class _Summary extends ConsumerWidget {
  const new({required this.report});

  final PendingReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = HorizontTheme.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final info = ref.watch(localInfoProvider).value;
    final ortsteil = info?.ortsteil(report.text('ortsteil'))?.name;
    final date = CalendarDate.tryParse(report.text('date'));
    final until = CalendarDate.tryParse(report.text('until'));
    final (line, title, meta) = switch (report.kind) {
      ReportKind.event => (
        [
          if (date != null) f.shortDate(date),
          ?report.text('time'),
        ].join(horizontMetaSeparator),
        report.text('title') ?? '',
        [?report.text('place'), ?ortsteil].join(horizontMetaSeparator),
      ),
      ReportKind.roadwork => (
        [
          if (report.payload['closed'] == true)
            l10n.roadClosed
          else
            l10n.roadWorks,
          if (until != null) l10n.roadUntil(f.shortDate(until)),
        ].join(horizontMetaSeparator),
        report.text('place') ?? '',
        [?report.text('note'), ?ortsteil].join(horizontMetaSeparator),
      ),
      ReportKind.verein => (
        l10n.vereinCategory(vereinCategoryKey(report.text('category'))),
        report.text('name') ?? '',
        [?ortsteil, ?report.text('url')].join(horizontMetaSeparator),
      ),
      ReportKind.correction => (
        switch (report.payload['change']) {
          'inactive' => l10n.correctionGone(_targetType(report)),
          _ => l10n.correctionChanged,
        },
        switch (report.payload['target']) {
          {'name': final String name} => name,
          _ => '',
        },
        report.text('note') ?? '',
      ),
      ReportKind.hofladen => (
        l10n.farmKind(report.text('kind') ?? 'hofladen'),
        report.text('name') ?? '',
        [
          switch (report.payload['products']) {
            final List<Object?> p => p.whereType<String>().join(', '),
            _ => '',
          },
          ?report.text('hoursText'),
          ?report.text('address'),
          ?ortsteil,
        ].where((t) => t.isNotEmpty).join(horizontMetaSeparator),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (line.isNotEmpty)
          Text(
            line,
            // An event's line is its date and time, measured; the other
            // kinds start with a named category.
            style: report.kind == ReportKind.event
                ? theme.data
                : horizontTextStyle(HzType.callout, theme.colors.textMuted),
          ),
        Text(title, style: Theme.of(context).textTheme.bodyLarge),
        if (meta.isNotEmpty)
          Text(
            meta,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: theme.colors.textMuted),
          ),
      ],
    );
  }
}

String _targetType(PendingReport r) => switch (r.payload['target']) {
  {'type': final String type} => type,
  _ => 'other',
};

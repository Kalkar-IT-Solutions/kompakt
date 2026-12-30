import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/community/report_sheet.dart';
import 'package:kalkar_kompakt/features/community/review_card.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:material_ui/material_ui.dart';

/// "Mitmachen": what is missing can be reported here, and what others
/// reported be checked. The flyers and the landing page link here.
class ReportScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hidden = ref.watch(hiddenReportsProvider).value?.length ?? 0;
    return DestinationPage(
      kennung: l10n.place,
      title: l10n.reportTitle,
      slivers: [
        SliverToBoxAdapter(
          child: PageSection(
            children: [
              Text(
                l10n.reportIntro,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: HzSpace.s16),
              RowCard(
                rows: [
                  for (final (kind, label, symbol) in [
                    (
                      ReportKind.event,
                      l10n.reportEventAction,
                      HorizontSymbols.calendarToday,
                    ),
                    (
                      ReportKind.roadwork,
                      l10n.reportRoadAction,
                      HorizontSymbols.construction,
                    ),
                    (
                      ReportKind.verein,
                      l10n.reportVereinAction,
                      HorizontSymbols.groups,
                    ),
                    (
                      ReportKind.hofladen,
                      l10n.reportFarmAction,
                      HorizontSymbols.storefront,
                    ),
                  ])
                    NavRow(
                      label: label,
                      symbol: symbol,
                      onTap: () => showReportSheet(context, kind),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SliverToBoxAdapter(child: ReviewCard()),
        const SliverToBoxAdapter(child: ReviewCard(isRoads: true)),
        if (hidden > 0)
          SliverToBoxAdapter(
            child: PageSection(
              children: [
                RowCard(
                  rows: [
                    NavRow(
                      label: l10n.flagShowAgain,
                      value: '$hidden',
                      symbol: HorizontSymbols.undo,
                      onTap: () =>
                          ref.read(hiddenReportsProvider.notifier).showAll(),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

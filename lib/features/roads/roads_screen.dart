import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/community/report_sheet.dart';
import 'package:kalkar_kompakt/features/community/review_card.dart';
import 'package:kalkar_kompakt/features/info/info_screen.dart';
import 'package:kalkar_kompakt/features/roads/road_work_entry.dart';
import 'package:kalkar_kompakt/features/roads/road_works.dart';
import 'package:kalkar_kompakt/features/today/today_section.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:material_ui/material_ui.dart';

/// Closures and road works: in Kalkar first (hand-kept and confirmed
/// reports), then the motorways around; reporting and checking below.
class RoadsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return DestinationPage(
      kennung: l10n.place,
      title: l10n.roadsTitle,
      onRefresh: () => ref.read(roadsProvider.notifier).refresh(),
      slivers: const [
        SliverToBoxAdapter(child: _RoadsSection()),
        SliverToBoxAdapter(child: ReviewCard(isRoads: true)),
        SliverToBoxAdapter(child: ReportInvite(kind: ReportKind.roadwork)),
      ],
    );
  }
}

class _RoadsSection extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Confirmed reports are all in Kalkar, so they lead.
    final community = ref.watch(communityProvider).value;
    final reported = community?.roadWorks ?? const [];
    bool isShown(RoadWork w) =>
        !(community?.isInactive(CorrectionType.roadwork, roadWorkKey(w)) ??
            false);
    return TodaySection<RoadReport>(
      title: null,
      reading: ref.watch(roadsProvider),
      unavailable: l10n.roadsUnavailable,
      onRetry: () => ref.invalidate(roadsProvider),
      children: (report) {
        final works = [...reported, ...report.works].where(isShown).toList();
        List<Widget> rows({required bool inTown}) => [
          for (final w in works)
            if (w.isInTown == inTown) RoadWorkEntry(work: w),
        ];
        final here = rows(inTown: true);
        final around = rows(inTown: false);
        return [
          if (works.isEmpty)
            HorizontStatusLine(HorizontStatus.positive, l10n.roadsNone),
          if (here.isNotEmpty) ...[
            SectionTitle(l10n.roadsHere),
            RowCard(rows: here),
          ],
          if (around.isNotEmpty) ...[
            if (here.isNotEmpty) const SizedBox(height: HzSpace.s24),
            SectionTitle(l10n.roadsAround),
            ShortList(rows: around, count: 5),
          ],
          if (report.news.isNotEmpty)
            Fold(
              title: l10n.roadsNews,
              brief: '${report.news.length}',
              rows: [for (final n in report.news) LinkRow(link: n)],
            ),
          SourceNote(l10n.roadsSource),
        ];
      },
    );
  }
}

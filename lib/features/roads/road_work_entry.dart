import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/community/correction_sheet.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/roads/road_works.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:material_ui/material_ui.dart';

/// A closure or works: road and section, its state as a badge (word and
/// shape, not colour alone) and until when; direction, limits, detour and
/// the announcement on a tap.
class RoadWorkEntry extends ConsumerWidget {
  const new({required this.work, super.key});

  final RoadWork work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final w = work;
    final (status, word) = w.isPlanned
        ? (HorizontStatus.neutral, l10n.roadPlanned)
        : w.isClosure
        ? (HorizontStatus.warning, l10n.roadClosed)
        : (HorizontStatus.info, l10n.roadWorks);
    final start = w.start;
    final end = w.end;
    final title = w.road == 'Kalkar' ? w.title : '${w.road} · ${w.title}';
    final url = w.url;
    final target = CorrectionTarget(
      CorrectionType.roadwork,
      roadWorkKey(w),
      title,
    );
    return FoldRow(
      title: title,
      lines: [
        Wrap(
          spacing: HzSpace.s8,
          runSpacing: HzSpace.s4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            HorizontBadge(status, label: word),
            MetaText(
              [
                if (w.isPlanned && start != null)
                  l10n.roadFrom(f.shortDate(start)),
                if (end != null) l10n.roadUntil(f.shortDate(end)),
                if (w.isReported) l10n.reportedByUsers,
              ].join(horizontMetaSeparator),
            ),
          ],
        ),
        CorrectionNote(target: target),
      ],
      details: [
        MetaText(
          [
            ?w.direction?.replaceAll('->', '→'),
            if (w.distanceKm == 0)
              l10n.roadInTown
            else
              l10n.roadDistance(w.distanceKm),
          ].join(horizontMetaSeparator),
        ),
        if (w.details case final String details) ...[
          const SizedBox(height: HzSpace.s4),
          Text(details, style: Theme.of(context).textTheme.bodyMedium),
        ],
        if (url != null)
          ActionRow(
            label: l10n.openLink,
            detail: url.host,
            symbol: HorizontSymbols.openInNew,
            onTap: (_) => openLink(context, ref, url),
          ),
        CorrectionLink(target: target, reportId: w.reportId),
      ],
    );
  }
}

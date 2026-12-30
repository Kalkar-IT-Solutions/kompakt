import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/community/correction_sheet.dart';
import 'package:kalkar_kompakt/features/community/report_sheet.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/info/info_screen.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';
import 'package:kalkar_kompakt/features/local/local_info.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:material_ui/material_ui.dart';

/// The key of a club's category for the localisations.
String vereinCategoryKey(String? category) => switch (category) {
  'Sport' => 'sport',
  'Schützen' => 'schuetzen',
  'Politik' => 'politik',
  'Musik/Tambourcorps' => 'tambour',
  'Musik/Chor' => 'chor',
  'Bruderschaft (kirchlich)' => 'bruderschaft',
  'Gilde (kirchlich)' => 'gilde',
  'Karneval' => 'karneval',
  'Landfrauen' => 'landfrauen',
  'Feuerwehr' => 'feuerwehr',
  _ => 'other',
};

/// The clubs of the chosen Ortsteil by category, then those of the whole
/// town (most clubs name no Ortsteil); without a choice all by category.
/// Each opens its own website, or its entry on kalkar.de. Confirmed
/// entries of users join in.
class VereineScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final info = ref.watch(localInfoProvider).value;
    final ortsteil = ref.watch(currentOrtsteilProvider);
    final reported = ref.watch(communityProvider).value?.vereine ?? const [];
    final known = {
      for (final v in info?.vereine ?? const <Verein>[]) vereinKey(v.name),
    };
    final community = ref.watch(communityProvider).value;
    final all =
        [
              ...?info?.vereine,
              for (final v in reported)
                if (!known.contains(vereinKey(v.name))) v,
            ]
            .where(
              (v) =>
                  !(community?.isInactive(
                        CorrectionType.verein,
                        vereinKey(v.name),
                      ) ??
                      false),
            )
            .toList();
    final id = ortsteil?.id;
    final local = [
      for (final v in all)
        if (id == null || v.ortsteile.contains(id)) v,
    ];
    final townWide = id == null
        ? const <Verein>[]
        : [
            for (final v in all)
              if (v.ortsteile.isEmpty) v,
          ];
    final groups = <String, List<Verein>>{};
    for (final v in local) {
      groups.putIfAbsent(vereinCategoryKey(v.category), () => []).add(v);
    }
    final ordered = groups.entries.toList()
      ..sort((a, b) => a.key == 'other' ? 1 : (b.key == 'other' ? -1 : 0));
    return DestinationPage(
      kennung: ortsteil?.name ?? l10n.place,
      title: l10n.vereineTitle,
      slivers: [
        SliverSections(
          children: [
            const SizedBox(height: HzSpace.s16),
            if (info == null)
              HorizontStatusLine(HorizontStatus.neutral, l10n.loading)
            else ...[
              if (local.isEmpty)
                HorizontStatusLine(
                  HorizontStatus.info,
                  l10n.vereineEmpty(ortsteil?.name ?? l10n.ortsteilAll),
                ),
              for (final MapEntry(key: category, value: list) in ordered)
                _Group(title: l10n.vereinCategory(category), vereine: list),
              if (townWide.isNotEmpty)
                _Group(title: l10n.vereineTownWide, vereine: townWide),
              const ReportInvite(kind: ReportKind.verein),
              LinkRow(
                link: InfoLink(
                  title: l10n.vereineSource,
                  url: info.vereinePage,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// A category with its number of clubs; the clubs on a tap.
class _Group extends StatelessWidget {
  const new({required this.title, required this.vereine});

  final String title;
  final List<Verein> vereine;

  @override
  Widget build(BuildContext context) => Fold(
    title: title,
    brief: '${vereine.length}',
    rows: [for (final v in vereine) _VereinRow(verein: v)],
  );
}

/// A club: its name, where it is at home, and its page.
class _VereinRow extends ConsumerWidget {
  const new({required this.verein});

  final Verein verein;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final info = ref.watch(localInfoProvider).value;
    final target = CorrectionTarget(
      CorrectionType.verein,
      vereinKey(verein.name),
      verein.name,
    );
    final where = verein.ortsteile
        .map((id) => info?.ortsteil(id)?.name)
        .nonNulls
        .join(', ');
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActionRow(
                label: verein.name,
                detail: [
                  if (where.isNotEmpty) where,
                  if (verein.isReported) l10n.reportedByUsers,
                  // Without its own website the club's entry on kalkar.de
                  // opens; say so instead of the host.
                  if (!verein.isReported)
                    verein.website?.host ?? l10n.vereinTownEntry,
                ].join(horizontMetaSeparator),
                symbol: HorizontSymbols.openInNew,
                onTap: (_) =>
                    openLink(context, ref, verein.website ?? verein.page),
              ),
              CorrectionNote(target: target),
            ],
          ),
        ),
        CorrectionButton(target: target, reportId: verein.reportId),
      ],
    );
  }
}

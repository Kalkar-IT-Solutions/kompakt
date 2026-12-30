import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/more/settings_screen.dart';
import 'package:kalkar_kompakt/features/sources/sources.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:material_ui/material_ui.dart';

/// Where everything in the app comes from, area by area, and how others
/// can use it. A source says its name, what it gives and its licence; the
/// way into the app and the way to use it open on a tap.
class SourcesScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<SourcesScreen> createState() => _SourcesScreenState();
}

class _SourcesScreenState extends ConsumerState<SourcesScreen> {
  /// The own data only stand under "all".
  Reuse _show = Reuse.own;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);
    final isGerman = locale.languageCode == 'de';
    final list = ref.watch(sourcesProvider).value;
    return DestinationPage(
      kennung: l10n.appTitle,
      title: l10n.sourcesTitle,
      slivers: [
        if (list != null)
          SliverSections(
            children: [
              Padding(
                padding: const EdgeInsets.only(
                  top: HzSpace.s16,
                  bottom: HzSpace.s16,
                ),
                child: Text(
                  l10n.sourcesIntro,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
              ChoiceBar<Reuse>(
                value: _show,
                options: [
                  (Reuse.own, l10n.sourcesAll),
                  (Reuse.free, l10n.sourcesFree),
                  (Reuse.ask, l10n.sourcesAsk),
                ],
                onChoose: (v) => setState(() => _show = v),
              ),
              for (final group in list.groups)
                if (_shown(group) case final rows when rows.isNotEmpty)
                  PageSection(
                    children: [
                      _GroupTitle(
                        isGerman ? group.de : group.en,
                        _symbols[group.id] ?? HorizontSymbols.info,
                      ),
                      RowCard(
                        rows: [
                          for (final s in rows)
                            _SourceRow(source: s, isGerman: isGerman),
                        ],
                      ),
                    ],
                  ),
              SourceNote(
                l10n.sourcesChecked(
                  formatsFor(locale.toString()).date(list.asOf),
                ),
              ),
            ],
          ),
      ],
    );
  }

  List<DataSource> _shown(SourceGroup group) => [
    for (final s in group.sources)
      if (_show == Reuse.own || s.licence.use == _show) s,
  ];
}

/// The signs of the areas the data stand in.
const Map<String, IconData> _symbols = {
  'wetter': HorizontSymbols.waves,
  'hilfe': HorizontSymbols.healthAndSafety,
  'strassen': HorizontSymbols.construction,
  'bus': HorizontSymbols.schedule,
  'abfall': HorizontSymbols.delete,
  'termine': HorizontSymbols.calendarToday,
  'karte': HorizontSymbols.map,
};

class _GroupTitle extends StatelessWidget {
  const new(this.text, this.symbol);

  final String text;
  final IconData symbol;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: HzSpace.s8),
    child: Row(
      children: [
        IconTile(symbol),
        const SizedBox(width: HzSpace.s12),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
      ],
    ),
  );
}

class _SourceRow extends ConsumerWidget {
  const new({required this.source, required this.isGerman});

  final DataSource source;
  final bool isGerman;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final body = Theme.of(context).textTheme.bodyMedium;
    final texts = isGerman ? source.de : source.en;
    final licence = source.licence;
    final licenceName = isGerman
        ? licence.name
        : licence.nameEn ?? licence.name;
    Widget link(String label, Uri url) => ActionRow(
      label: label,
      symbol: HorizontSymbols.openInNew,
      onTap: (_) => openLink(context, ref, url),
    );
    return FoldRow(
      title: isGerman ? source.name : source.nameEn ?? source.name,
      lines: [
        MetaText(texts.what),
        Padding(
          padding: const EdgeInsets.only(top: HzSpace.s4),
          child: Wrap(
            spacing: HzSpace.s8,
            runSpacing: HzSpace.s4,
            children: [
              HorizontBadge(switch (licence.use) {
                Reuse.free => HorizontStatus.positive,
                Reuse.ask || Reuse.own => HorizontStatus.neutral,
              }, label: licenceName),
              if (source.isLive)
                HorizontBadge(HorizontStatus.info, label: l10n.sourcesLive),
            ],
          ),
        ),
      ],
      details: [
        Text(texts.way, style: body),
        const SizedBox(height: HzSpace.s12),
        Text(l10n.sourcesReuse, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: HzSpace.s2),
        Text(texts.reuse, style: body),
        const SizedBox(height: HzSpace.s8),
        link(l10n.sourcesOpenSource, source.url),
        if (source.data case final Uri d) link(l10n.sourcesOpenData, d),
        if (licence.url case final Uri l) link(l10n.sourcesOpenLicence, l),
      ],
    );
  }
}

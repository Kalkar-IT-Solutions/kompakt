import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/core/opening_hours.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/info/about.dart';
import 'package:kalkar_kompakt/features/info/info_repository.dart';
import 'package:kalkar_kompakt/features/info/parking.dart';
import 'package:kalkar_kompakt/features/info/pharmacies.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';
import 'package:kalkar_kompakt/features/local/nearby_section.dart';
import 'package:kalkar_kompakt/features/partners/partner_slot_view.dart';
import 'package:kalkar_kompakt/features/partners/partners.dart';
import 'package:kalkar_kompakt/features/today/today_words.dart';
import 'package:kalkar_kompakt/features/transit/departures_view.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/destination_page.dart';
import 'package:material_ui/material_ui.dart';

/// Rathaus, Touristik-Info, ferries, the gazette and links, then who made
/// the app.
class InfoScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final info = ref.watch(townInfoProvider);
    return DestinationPage(
      kennung: l10n.place,
      title: l10n.navInfo,
      slivers: [
        ...switch (info) {
          AsyncData(:final value) => [
            SliverSections(
              children: [
                // The emergency numbers stay open; everything else opens
                // on a tap.
                for (final s in value.sections.where((s) => s.isPinned))
                  _PinnedSection(section: s),
                const SizedBox(height: HzSpace.s16),
                const PharmaciesOnDuty(),
                const DeparturesView(),
                const NearbySection(),
                for (final s in value.sections.where((s) => !s.isPinned))
                  _FactSection(section: s),
                const ParkingSection(),
                if (value.gazette.isNotEmpty || value.gazettePage != null)
                  _Gazette(info: value),
                if (value.links.isNotEmpty)
                  Fold(
                    title: l10n.infoLinks,
                    rows: [for (final l in value.links) LinkRow(link: l)],
                  ),
                const PartnerSlotView(PartnerSlot.info),
                const AboutSection(),
              ],
            ),
          ],
          AsyncError(error: final FetchFailure f) => [
            SliverToBoxAdapter(
              child: HorizontStatusLine(
                HorizontStatus.critical,
                l10n.infoUnavailable(failureText(f, l10n)),
              ),
            ),
          ],
          _ => [
            SliverToBoxAdapter(
              child: HorizontStatusLine(HorizontStatus.neutral, l10n.loading),
            ),
          ],
        },
      ],
    );
  }
}

/// Facts in sight at once: the emergency numbers.
class _PinnedSection extends StatelessWidget {
  const new({required this.section});

  final InfoSection section;

  @override
  Widget build(BuildContext context) => PageSection(
    title: section.titleIn(Localizations.localeOf(context).languageCode),
    children: [
      RowCard(
        rows: [
          for (final f in section.facts) RowInset(child: FactRow(fact: f)),
        ],
      ),
    ],
  );
}

/// A place or service: its name, whether it is open, and its facts on a
/// tap.
class _FactSection extends ConsumerWidget {
  const new({required this.section});

  final InfoSection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = section.hours;
    return Fold(
      title: section.titleIn(Localizations.localeOf(context).languageCode),
      brief: hours == null
          ? null
          : openState(context, hours, ref.watch(clockProvider).now()).$2,
      rows: [for (final f in section.facts) FactRow(fact: f)],
    );
  }
}

/// "Jetzt geöffnet · bis 12:30" or "Geschlossen · öffnet Di. 27.10.,
/// 08:00", with the state's glyph.
class OpenNowLine extends ConsumerWidget {
  const new({required this.hours, super.key});

  final OpeningHours hours;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (status, text) = openState(
      context,
      hours,
      ref.watch(clockProvider).now(),
    );
    return HorizontStatusLine(status, text);
  }
}

/// The state of [hours] at [now] and its words.
(HorizontStatus, String) openState(
  BuildContext context,
  OpeningHours hours,
  DateTime now,
) {
  final l10n = AppLocalizations.of(context);
  final f = formatsFor(Localizations.localeOf(context).toString());
  return switch (hours.stateAt(now)) {
    OpenNow(:final until) => (
      HorizontStatus.positive,
      l10n.infoOpenUntil(f.time(until)),
    ),
    ClosedNow(opensAt: final DateTime at) => (
      HorizontStatus.neutral,
      l10n.infoClosedOpensAt(f.timeRelativeTo(at, now)),
    ),
    ClosedNow() => (HorizontStatus.neutral, l10n.infoClosed),
  };
}

/// A [Fact] in the reader's language as a [HorizontFact]; its link opens
/// outside the app.
class FactRow extends ConsumerWidget {
  const new({required this.fact, super.key});

  final Fact fact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = Localizations.localeOf(context).languageCode;
    final link = fact.link;
    return HorizontFact(
      term: fact.termIn(lang),
      value: fact.valueIn(lang),
      onTap: link == null ? null : () => openLink(context, ref, link),
      external: true,
      // Between dividers each row is a touch target.
      padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
    );
  }
}

class _Gazette extends StatelessWidget {
  const new({required this.info});

  final TownInfo info;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final page = info.gazettePage;
    final date = info.gazette.firstOrNull?.date;
    return Fold(
      title: l10n.infoGazette,
      brief: date == null ? null : f.date(date),
      rows: [
        for (final l in [
          ...info.gazette.take(5),
          if (page != null) InfoLink(title: l10n.infoGazetteAll, url: page),
        ])
          LinkRow(link: l),
      ],
    );
  }
}

/// A link with its date in mono, opening in the browser.
class LinkRow extends ConsumerWidget {
  const new({required this.link, this.meta, super.key});

  final InfoLink link;

  /// A quiet line below the title.
  final String? meta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = HorizontTheme.of(context);
    final date = link.date;
    final f = formatsFor(Localizations.localeOf(context).toString());
    return Semantics(
      link: true,
      hint: l10n.openLink,
      child: InkWell(
        onTap: () => openLink(context, ref, link.url),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HzSize.row),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (date != null)
                        Text(
                          f.date(date),
                          style: theme.data.copyWith(
                            color: theme.colors.textMuted,
                          ),
                        ),
                      Text(
                        link.titleIn(l10n.localeName),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      if (meta case final String m) MetaText(m),
                    ],
                  ),
                ),
                ExcludeSemantics(
                  child: Icon(
                    HorizontSymbols.openInNew,
                    size: HzIconSize.row,
                    color: theme.colors.accentText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

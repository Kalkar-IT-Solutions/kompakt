import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/features/info/info_screen.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';
import 'package:kalkar_kompakt/features/local/local_info.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/local/parish_news.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:kalkar_kompakt/shell/ortsteil_button.dart';
import 'package:material_ui/material_ui.dart';

const _subhead = EdgeInsetsDirectional.only(
  top: HzSpace.s16,
  bottom: HzSpace.s4,
);

Uri _map(String address) => Uri.https('www.openstreetmap.org', '/search', {
  'query': '$address, 47546 Kalkar',
});

/// What is in the chosen Ortsteil: churches with the link to their service
/// times, the parishes' news and meeting places. Without a choice it asks
/// for one.
class NearbySection extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final info = ref.watch(localInfoProvider).value;
    final ortsteil = ref.watch(currentOrtsteilProvider);
    if (info == null) return const SizedBox.shrink();
    final id = ortsteil?.id;
    final churches = id == null
        ? const <(Church, Parish)>[]
        : info.churchesIn(id);
    final parishes = {
      for (final (_, p) in id == null ? info.churchesIn(null) : churches) p,
    };
    final places = id == null ? null : info.places[id];
    return Fold(
      title: l10n.localTitle,
      brief: ortsteil?.name,
      rows: [
        if (id == null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
                child: HorizontStatusLine(HorizontStatus.info, l10n.localHint),
              ),
              const OrtsteilButton(),
              const SizedBox(height: HzSpace.s12),
            ],
          ),
        for (final (church, _) in churches)
          FactRow(
            fact: Fact(
              term: church.name,
              value: church.address ?? church.name,
              link: switch (church.address) {
                final String address => _map(address),
                null => null,
              },
            ),
          ),
        for (final p in parishes)
          if (p.services case final Uri services)
            LinkRow(
              link: InfoLink(title: l10n.localServices(p.name), url: services),
            ),
        if (places != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: _subhead, child: Kennung(l10n.localPlaces)),
              for (final item in places.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: HzSpace.s8),
                  child: Text(
                    item,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
            ],
          ),
        const _ParishNews(),
      ],
    );
  }
}

/// The Catholic parishes' current bulletin and their three newest items.
/// Leaves no trace when the backend does not answer.
class _ParishNews extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final parish = ref.watch(parishNewsProvider).value;
    if (parish == null) return const SizedBox.shrink();
    final bulletin = parish.bulletin;
    final bulletinDate = bulletin?.date;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(padding: _subhead, child: Kennung(l10n.localParish)),
        if (bulletin != null && bulletinDate != null) ...[
          const Divider(),
          LinkRow(
            link: InfoLink(
              title: l10n.localBulletin(f.date(bulletinDate)),
              url: bulletin.url,
            ),
          ),
        ],
        for (final item in parish.news.take(3)) ...[
          const Divider(),
          LinkRow(link: item),
        ],
      ],
    );
  }
}

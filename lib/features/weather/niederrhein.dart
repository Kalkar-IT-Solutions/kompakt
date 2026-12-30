import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/formats.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/kalkar_api.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/info/info_screen.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:material_ui/material_ui.dart';

/// Hubert Reyers' forecast in words, "Wetter am Niederrhein". The app only
/// links to it; the backend reads when it was updated, nothing of the
/// text.
final Uri niederrheinUrl = Uri.https('wetter-niederrhein.de', '/');

/// When the page was last updated and will be next; null when unknown.
typedef NiederrheinStamp = ({DateTime? lastUpdate, DateTime? nextUpdate});

abstract interface class NiederrheinRepository {
  Future<Result<NiederrheinStamp, FetchFailure>> stamp();
}

final class ApiNiederrheinRepository implements NiederrheinRepository {
  new(this._client);

  final http.Client _client;

  @override
  Future<Result<NiederrheinStamp, FetchFailure>> stamp() async =>
      switch (await fetchJson(_client, kalkarApi('/wetter-niederrhein.json'))) {
        Ok(value: final Map<String, Object?> json) => Ok((
          lastUpdate: jsonInstant(json['lastUpdate']),
          nextUpdate: jsonInstant(json['nextUpdate']),
        )),
        Ok() => const Err(FormatFailure()),
        Err(:final failure) => Err(failure),
      };
}

final niederrheinRepositoryProvider = Provider<NiederrheinRepository>(
  (ref) => ApiNiederrheinRepository(ref.watch(httpClientProvider)),
);

/// The stamp; null while loading or when the backend does not answer (the
/// link shows without it).
final niederrheinProvider = FutureProvider<NiederrheinStamp?>((ref) async {
  final result = await ref.watch(niederrheinRepositoryProvider).stamp();
  return switch (result) {
    Ok(:final value) => value,
    Err() => null,
  };
});

/// The link on the weather page: who writes it, when it was updated and
/// when the next update comes.
class NiederrheinLink extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final f = formatsFor(Localizations.localeOf(context).toString());
    final now = ref.watch(clockProvider).now();
    final stamp = ref.watch(niederrheinProvider).value;
    final last = stamp?.lastUpdate;
    final next = stamp?.nextUpdate;
    final meta = [
      if (last != null) l10n.niederrheinUpdated(f.timeRelativeTo(last, now)),
      if (next != null && next.isAfter(now))
        l10n.niederrheinNext(f.timeRelativeTo(next, now)),
    ].join(horizontMetaSeparator);
    return Fold(
      title: l10n.niederrheinTitle,
      brief: 'Hubert Reyers',
      rows: [
        LinkRow(
          link: InfoLink(title: l10n.niederrheinText, url: niederrheinUrl),
          meta: meta.isEmpty ? null : meta,
        ),
      ],
    );
  }
}

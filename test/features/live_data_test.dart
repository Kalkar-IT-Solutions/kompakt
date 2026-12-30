import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';
import 'package:kalkar_kompakt/features/events/events_repository.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/info/info_repository.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';

import '../helpers.dart';

final _liveMeeting = TownEvent(
  title: 'Rat der Stadt',
  kind: EventKind.council,
  start: DateTime(2027, 2, 4, 17),
);

void main() {
  group('council', () {
    test('the backend answer becomes meetings', () async {
      final repo = ApiCouncilRepository(
        MockClient((request) async {
          expect(request.url.path, '/functions/v1/kalkar-kompakt/council.json');
          return http.Response(
            '{"events":[{"title":"Rat der Stadt","kind":"council", '
            '"start":"2027-02-04T17:00:00","place":"Ratssaal"}]}',
            200,
          );
        }),
      );
      final result = await repo.upcoming();
      expect((result as Ok).value, [
        isA<TownEvent>()
            .having((e) => e.kind, 'kind', EventKind.council)
            .having((e) => e.start, 'start', DateTime(2027, 2, 4, 17)),
      ]);
    });

    test('live meetings replace the seed ones, events stay', () async {
      final repo = CombinedEventsRepository(
        SeedEventsRepository(FileAssetBundle()),
        FakeCouncilRepository(Ok([_liveMeeting])),
      );
      final events =
          ((await repo.all()) as Ok<List<TownEvent>, FetchFailure>).value;
      final council = events.where((e) => e.kind == EventKind.council);
      expect(council, [_liveMeeting]);
      expect(events.where((e) => e.kind == EventKind.event), isNotEmpty);
    });

    test('without the portal the seed meetings stay', () async {
      final repo = CombinedEventsRepository(
        SeedEventsRepository(FileAssetBundle()),
        FakeCouncilRepository(const Err(NetworkFailure())),
      );
      final events =
          ((await repo.all()) as Ok<List<TownEvent>, FetchFailure>).value;
      expect(events.where((e) => e.kind == EventKind.council), isNotEmpty);
    });
  });

  group('gazette', () {
    test('titles as the town cites them', () {
      expect(gazetteTitle('Amtsblatt, 17. Ausgabe 2026'), 'Amtsblatt 17/2026');
      expect(gazetteTitle('Sonderausgabe'), 'Sonderausgabe');
    });

    test('live issues replace the seed list', () async {
      final latest = InfoLink(
        title: 'Amtsblatt 18/2026',
        url: Uri.parse('https://abi.kalkar.de/tops/?__=x'),
      );
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          assetBundleProvider.overrideWithValue(FileAssetBundle()),
          gazetteRepositoryProvider.overrideWithValue(
            FakeGazetteRepository(Ok([latest])),
          ),
        ],
      );
      final info = await container.read(townInfoProvider.future);
      expect(info.gazette, [latest]);
      expect(info.sections, isNotEmpty);
    });

    test('the backend answer is read and renamed', () async {
      final repo = ApiGazetteRepository(
        MockClient(
          (_) async => http.Response.bytes(
            '{"issues":[{"title":"Amtsblatt, 17. Ausgabe 2026", '
                    '"date":"2026-10-13","url":"https://abi.kalkar.de/tops/"}]}'
                .codeUnits,
            200,
          ),
        ),
      );
      final issues = ((await repo.issues()) as Ok).value as List<InfoLink>;
      expect(issues.single.title, 'Amtsblatt 17/2026');
    });
  });
}

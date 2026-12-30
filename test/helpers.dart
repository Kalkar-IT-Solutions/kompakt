import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalkar_kompakt/app.dart';
import 'package:kalkar_kompakt/core/appearance.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/language.dart';
import 'package:kalkar_kompakt/core/link_launcher.dart';
import 'package:kalkar_kompakt/core/notifications/notification_gateway.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';
import 'package:kalkar_kompakt/core/sharer.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/events/events_repository.dart';
import 'package:kalkar_kompakt/features/events/my_calendar.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/info/info_repository.dart';
import 'package:kalkar_kompakt/features/info/pharmacies.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/features/local/parish_news.dart';
import 'package:kalkar_kompakt/features/map/map_canvas.dart';
import 'package:kalkar_kompakt/features/partners/partners.dart';
import 'package:kalkar_kompakt/features/pollen/pollen_forecast.dart';
import 'package:kalkar_kompakt/features/pollen/pollen_repository.dart';
import 'package:kalkar_kompakt/features/roads/road_works.dart';
import 'package:kalkar_kompakt/features/support/tip_store.dart';
import 'package:kalkar_kompakt/features/transit/departures.dart';
import 'package:kalkar_kompakt/features/warnings/warning.dart';
import 'package:kalkar_kompakt/features/warnings/warnings_repository.dart';
import 'package:kalkar_kompakt/features/waste/waste_providers.dart';
import 'package:kalkar_kompakt/features/waste/waste_settings.dart';
import 'package:kalkar_kompakt/features/water_level/gauge_reading.dart';
import 'package:kalkar_kompakt/features/water_level/water_level_repository.dart';
import 'package:kalkar_kompakt/features/weather/forecast.dart';
import 'package:kalkar_kompakt/features/weather/niederrhein.dart';
import 'package:kalkar_kompakt/features/weather/weather.dart';
import 'package:kalkar_kompakt/features/weather/weather_repository.dart';
import 'package:kalkar_kompakt/feedback/feedback_setup.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:material_ui/material_ui.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

/// 26 October 2026, 19:00 local time.
final DateTime testNow = DateTime(2026, 10, 26, 19);

final Weather testWeather = Weather(
  observedAt: DateTime(2026, 10, 26, 18, 30),
  condition: WeatherCondition.rain,
  stationName: 'Xanten',
  temperatureCelsius: 10.9,
  windSpeedKmh: 15.1,
  windGustKmh: 23,
  windDirectionDegrees: 200,
  precipitationLastHourMm: 0.12,
  relativeHumidityPercent: 83,
);

final List<GaugeReading> testGauges = [
  GaugeReading(
    station: GaugeStation.rees,
    levelCm: 90,
    measuredAt: DateTime(2026, 10, 26, 18, 45),
    level: GaugeLevel.low,
    riverKm: 837.4,
  ),
  GaugeReading(
    station: GaugeStation.emmerich,
    levelCm: 50,
    measuredAt: DateTime(2026, 10, 26, 18, 45),
    level: GaugeLevel.normal,
    riverKm: 851.9,
  ),
];

final List<Warning> testWarnings = [
  Warning(
    id: 'mow.1',
    headline: 'Hochwasser am Rhein',
    severity: WarningSeverity.severe,
    provider: 'MOWAS',
    sentAt: DateTime(2026, 10, 26, 15),
  ),
];

/// Answers with the queued results in order, then repeats the last one.
class Answers<T> {
  new(this._results);

  final List<Result<T, FetchFailure>> _results;
  int calls = 0;

  Future<Result<T, FetchFailure>> next() async {
    final i = calls < _results.length ? calls : _results.length - 1;
    calls++;
    return _results[i];
  }
}

class FakeWeatherRepository implements WeatherRepository {
  new(this.answers);

  final Answers<Weather> answers;

  @override
  Future<Result<Weather, FetchFailure>> current() => answers.next();
}

class FakeWaterLevelRepository implements WaterLevelRepository {
  new(this.answers);

  final Answers<List<GaugeReading>> answers;

  @override
  Future<Result<List<GaugeReading>, FetchFailure>> current() => answers.next();
}

class FakeWarningsRepository implements WarningsRepository {
  new(this.answers);

  final Answers<List<Warning>> answers;

  @override
  Future<Result<List<Warning>, FetchFailure>> current() => answers.next();
}

final PollenForecast testPollen = PollenForecast(
  regionName: 'Rhein.-Westfäl. Tiefland',
  issuedAt: DateTime(2026, 10, 26, 11),
  today: const {
    PollenType.hasel: PollenLevel.noneToLow,
    PollenType.erle: PollenLevel.none,
  },
  tomorrow: const {},
);

class FakePollenRepository implements PollenRepository {
  new(this.answers);

  final Answers<PollenForecast> answers;

  @override
  Future<Result<PollenForecast, FetchFailure>> current() => answers.next();
}

/// Reads assets straight from the project, synchronously: widget tests run
/// on fake time, in which real asset I/O would never finish.
class FileAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) =>
      SynchronousFuture(ByteData.sublistView(File(key).readAsBytesSync()));

  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      SynchronousFuture(File(key).readAsStringSync());
}

class FakeCouncilRepository implements CouncilRepository {
  new(this.answer);

  final Result<List<TownEvent>, FetchFailure> answer;

  @override
  Future<Result<List<TownEvent>, FetchFailure>> upcoming() async => answer;
}

class FakeClubEventsRepository implements ClubEventsRepository {
  new(this.answer);

  final Result<List<TownEvent>, FetchFailure> answer;

  @override
  Future<Result<List<TownEvent>, FetchFailure>> upcoming() async => answer;
}

class FakeParishNewsRepository implements ParishNewsRepository {
  new(this.answer);

  final Result<ParishNews, FetchFailure> answer;

  @override
  Future<Result<ParishNews, FetchFailure>> current() async => answer;
}

class FakePartnerRepository implements PartnerRepository {
  new(this.answer);

  final Result<PartnerBoard, FetchFailure> answer;

  @override
  Future<Result<PartnerBoard, FetchFailure>> board() async => answer;
}

class FakeGazetteRepository implements GazetteRepository {
  new(this.answer);

  final Result<List<InfoLink>, FetchFailure> answer;

  @override
  Future<Result<List<InfoLink>, FetchFailure>> issues() async => answer;
}

class FakeNiederrheinRepository implements NiederrheinRepository {
  new(this.answer);

  final Result<NiederrheinStamp, FetchFailure> answer;

  @override
  Future<Result<NiederrheinStamp, FetchFailure>> stamp() async => answer;
}

class FakeForecastRepository implements ForecastRepository {
  new(this.answer);

  final Result<Forecast, FetchFailure> answer;

  @override
  Future<Result<Forecast, FetchFailure>> next(DateTime now) async => answer;
}

/// The forecast from the recorded Bright Sky answer of 27 October 2026.
final Forecast testForecast = parseBrightSkyForecast(
  jsonDecode(File('test/fixtures/brightsky_forecast.json').readAsStringSync()),
)!;

class FakeRoadsRepository implements RoadsRepository {
  new(this.answer);

  final Result<RoadReport, FetchFailure> answer;

  @override
  Future<Result<RoadReport, FetchFailure>> current() async => answer;
}

class FakePharmaciesRepository implements PharmaciesRepository {
  new(this.answer);

  final Result<List<DutyPharmacy>, FetchFailure> answer;

  @override
  Future<Result<List<DutyPharmacy>, FetchFailure>> onDuty() async => answer;
}

class FakeDeparturesRepository implements DeparturesRepository {
  new(this.answer);

  final Result<StopBoard, FetchFailure> answer;

  @override
  Future<Result<StopBoard, FetchFailure>> next(BusStop stop) async => answer;
}

const testRoads = RoadReport(
  works: [
    RoadWork(
      road: 'Kalkar',
      title: 'Altkalkarer Straße (Altkalkarer Tor)',
      distanceKm: 0,
      isClosure: true,
      start: CalendarDate(2026, 10, 5),
      end: CalendarDate(2027, 3, 7),
      details: 'Gesperrt für Autos; zu Fuß und mit dem Rad frei.',
    ),
    RoadWork(
      road: 'A3',
      title: 'Emmerich-Ost - Löwenberger Landwehr',
      direction: 'Arnheim -> Oberhausen',
      distanceKm: 12,
      end: CalendarDate(2026, 12, 5),
    ),
  ],
  news: [],
);

final testPharmacies = [
  const DutyPharmacy(
    name: 'Markt-Apotheke',
    address: 'Hagsche Straße 100, 47533 Kleve',
    phone: '02821/18175',
    day: CalendarDate(2026, 10, 26),
    distanceKm: 12,
  ),
];

final testBoard = StopBoard(
  fetchedAt: testNow,
  departures: [
    Departure(
      line: '48',
      destination: 'Kalkar Am Bollwerk',
      planned: DateTime(2026, 10, 26, 19, 7),
      estimated: DateTime(2026, 10, 26, 19, 10),
    ),
    Departure(
      line: 'X32',
      destination: 'Kleve Bahnhof',
      planned: DateTime(2026, 10, 27, 6, 10),
    ),
  ],
  notices: const [],
);

class FakeCommunityRepository implements CommunityRepository {
  new({
    this.open = const {},
    this.data = const CommunityData(),
    this.pending,
    this.submitAnswer = const Ok(null),
    this.flagAnswer = const Ok(null),
  });

  final CommunityData data;
  final Map<String, OpenCorrection> open;
  final PendingReport? pending;
  final Result<void, FetchFailure> submitAnswer;
  final Result<void, FetchFailure> flagAnswer;
  final submitted = <(ReportKind, Map<String, Object?>)>[];
  final votes = <(String, bool)>[];
  final flags = <(String, FlagReason)>[];

  @override
  Future<Result<void, FetchFailure>> submit(
    ReportKind kind,
    Map<String, Object?> payload,
  ) async {
    submitted.add((kind, payload));
    return submitAnswer;
  }

  @override
  Future<Result<PendingReport?, FetchFailure>> nextReview(
    Set<ReportKind> kinds,
  ) async => Ok(kinds.contains(pending?.kind) ? pending : null);

  @override
  Future<Result<void, FetchFailure>> vote(
    String id, {
    required bool confirms,
  }) async {
    votes.add((id, confirms));
    return const Ok(null);
  }

  @override
  Future<Result<void, FetchFailure>> flag(String id, FlagReason reason) async {
    flags.add((id, reason));
    return flagAnswer;
  }

  @override
  Future<Result<CommunityData, FetchFailure>> approved() async => Ok(data);

  @override
  Future<Result<Map<String, OpenCorrection>, FetchFailure>>
  openCorrections() async => Ok(open);
}

class FakeHiddenReportsRepository implements HiddenReportsRepository {
  new([this.ids = const {}]);

  Set<String> ids;

  @override
  Future<Set<String>> load() async => ids;

  @override
  Future<void> save(Set<String> ids) async => this.ids = ids;
}

/// Records the links the app asked to open.
class RecordingLinkLauncher implements LinkLauncher {
  final List<Uri> opened = [];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

/// Records what the app handed to the share sheet.
class RecordingSharer implements Sharer {
  final List<String> texts = [];
  final List<(String, String)> calendars = [];

  @override
  Future<void> text(String text, {Rect? origin}) async => texts.add(text);

  @override
  Future<void> calendar(String name, String ics, {Rect? origin}) async =>
      calendars.add((name, ics));
}

/// Overrides for every source, the clock, settings, notifications and
/// links; no network and no plugins in tests. The seed files come from the
/// real assets, which fit the fixed clock.
List<Override> testOverrides({
  TipStore tips = const NoTipStore(),
  Result<Weather, FetchFailure>? weather,
  Result<List<GaugeReading>, FetchFailure>? gauges,
  Result<List<Warning>, FetchFailure>? warnings,
  Result<PollenForecast, FetchFailure>? pollen,
  WasteSettings settings = const WasteSettings(),
  NotificationGateway? notifications,
  LinkLauncher? links,
  Sharer? sharer,
  Result<List<TownEvent>, FetchFailure> council = const Err(NetworkFailure()),
  Result<List<InfoLink>, FetchFailure> gazette = const Err(NetworkFailure()),
  Locale device = const Locale('de'),
  AppLanguage language = AppLanguage.system,
  Set<String>? savedEvents,
  String? ortsteil,
  Result<List<TownEvent>, FetchFailure> clubEvents = const Err(
    NetworkFailure(),
  ),
  Result<ParishNews, FetchFailure> parishNews = const Err(NetworkFailure()),
  Result<PartnerBoard, FetchFailure> partners = const Err(NetworkFailure()),
  Result<RoadReport, FetchFailure> roads = const Ok(testRoads),
  Result<List<DutyPharmacy>, FetchFailure>? pharmacies,
  Result<StopBoard, FetchFailure>? departures,
  CommunityRepository? community,
  HiddenReportsRepository? hiddenReports,
  bool partnersEnabled = false,
  Result<Forecast, FetchFailure>? forecast,
}) => [
  hiddenReportsRepositoryProvider.overrideWithValue(
    hiddenReports ?? FakeHiddenReportsRepository(),
  ),
  niederrheinRepositoryProvider.overrideWithValue(
    FakeNiederrheinRepository(
      Ok((
        lastUpdate: DateTime(2026, 10, 26, 13, 30),
        nextUpdate: DateTime(2026, 10, 27, 6, 30),
      )),
    ),
  ),
  forecastRepositoryProvider.overrideWithValue(
    FakeForecastRepository(forecast ?? Ok(testForecast)),
  ),
  // The MapLibre platform view does not run in widget tests.
  // All pins at once (a lazy list would build only those in view).
  mapCanvasProvider.overrideWithValue(
    (points, onTap) => SingleChildScrollView(
      // Below the topics floating on the map.
      padding: const EdgeInsets.only(top: 80),
      child: Column(
        children: [
          for (final p in points)
            TextButton(onPressed: () => onTap(p), child: Text(p.title)),
        ],
      ),
    ),
  ),
  partnersEnabledProvider.overrideWithValue(partnersEnabled),
  communityRepositoryProvider.overrideWithValue(
    community ?? FakeCommunityRepository(),
  ),
  roadsRepositoryProvider.overrideWithValue(FakeRoadsRepository(roads)),
  pharmaciesRepositoryProvider.overrideWithValue(
    FakePharmaciesRepository(pharmacies ?? Ok(testPharmacies)),
  ),
  departuresRepositoryProvider.overrideWithValue(
    FakeDeparturesRepository(departures ?? Ok(testBoard)),
  ),
  partnerRepositoryProvider.overrideWithValue(FakePartnerRepository(partners)),
  parishNewsRepositoryProvider.overrideWithValue(
    FakeParishNewsRepository(parishNews),
  ),
  ortsteilRepositoryProvider.overrideWithValue(
    InMemoryOrtsteilRepository(ortsteil),
  ),
  clubEventsRepositoryProvider.overrideWithValue(
    FakeClubEventsRepository(clubEvents),
  ),
  deviceLocaleProvider.overrideWithValue(device),
  languageRepositoryProvider.overrideWithValue(
    InMemoryLanguageRepository(language),
  ),
  savedEventsRepositoryProvider.overrideWithValue(
    InMemorySavedEventsRepository(savedEvents),
  ),
  councilRepositoryProvider.overrideWithValue(FakeCouncilRepository(council)),
  gazetteRepositoryProvider.overrideWithValue(FakeGazetteRepository(gazette)),
  assetBundleProvider.overrideWithValue(FileAssetBundle()),
  wasteSettingsRepositoryProvider.overrideWithValue(
    InMemoryWasteSettingsRepository(settings),
  ),
  notificationGatewayProvider.overrideWithValue(
    notifications ?? FakeNotificationGateway(),
  ),
  sharerProvider.overrideWithValue(sharer ?? RecordingSharer()),
  appearanceRepositoryProvider.overrideWithValue(
    InMemoryAppearanceRepository(),
  ),
  linkLauncherProvider.overrideWithValue(links ?? RecordingLinkLauncher()),
  tipStoreProvider.overrideWithValue(tips),
  pollenRepositoryProvider.overrideWithValue(
    FakePollenRepository(Answers([pollen ?? Ok(testPollen)])),
  ),
  clockProvider.overrideWithValue(FixedClock(testNow)),
  weatherRepositoryProvider.overrideWithValue(
    FakeWeatherRepository(Answers([weather ?? Ok(testWeather)])),
  ),
  waterLevelRepositoryProvider.overrideWithValue(
    FakeWaterLevelRepository(Answers([gauges ?? Ok(testGauges)])),
  ),
  warningsRepositoryProvider.overrideWithValue(
    FakeWarningsRepository(Answers([warnings ?? const Ok([])])),
  ),
];

/// Pumps the whole app at [size] logical pixels with [textScale], on the
/// page at [route].
Future<void> pumpApp(
  WidgetTester tester, {
  Size size = const Size(375, 812),
  double textScale = 1,
  List<Override>? overrides,
  String route = AppRoutes.home,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: overrides ?? testOverrides(),
      child: const KalkarKompaktApp(),
    ),
  );
  await tester.pumpAndSettle();
  // As `startFeedback` does, which does not run here.
  feedbackScope = ProviderScope.containerOf(
    tester.element(find.byType(Navigator).first),
  );
  addTearDown(() => feedbackScope = null);
  if (route != AppRoutes.home) await goTo(tester, route);
}

/// Opens the page at [route] as a link would.
Future<void> goTo(WidgetTester tester, String route) async {
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(appRouterProvider)
      .go(route);
  await tester.pumpAndSettle();
}

/// Opens the part of the page behind [title] (or shows the rest of a list).
Future<void> unfold(WidgetTester tester, String title) async {
  final target = find.text(title).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Shows every list on the page in full.
Future<void> showAll(WidgetTester tester) async {
  final more = find.textContaining(RegExp(r'^\d+ weitere anzeigen$'));
  while (more.evaluate().isNotEmpty) {
    await tester.ensureVisible(more.first);
    await tester.pumpAndSettle();
    await tester.tap(more.first);
    await tester.pumpAndSettle();
  }
}

/// A store that offers all three tips and sells none.
class OfferingTipStore implements TipStore {
  const new();

  @override
  Future<List<TipOffer>> offers() async => const [
    (tip: Tip.small, price: '1,99 €'),
    (tip: Tip.medium, price: '4,99 €'),
    (tip: Tip.large, price: '9,99 €'),
  ];

  @override
  Stream<TipOutcome> get outcomes => const Stream.empty();

  @override
  Future<void> buy(Tip tip) async {}
}

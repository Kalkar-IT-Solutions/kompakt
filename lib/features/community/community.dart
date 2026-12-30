import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/kalkar_api.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/farm_shops/farm_shop.dart';
import 'package:kalkar_kompakt/features/local/local_info.dart';
import 'package:kalkar_kompakt/features/roads/road_works.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What users may report; the names are the backend's.
enum ReportKind { event, roadwork, verein, hofladen, correction }

/// Why an entry of another user is inappropriate; the names are the
/// backend's.
enum FlagReason { offensive, spam, personal, other }

/// The kinds of entries a correction can be about.
/// `ort`: a place on the map from OpenStreetMap, keyed by its OSM id.
enum CorrectionType { event, roadwork, verein, hofladen, ort }

/// A known entry a correction is about: its kind, the key the app finds it
/// by, and its name for the people who check.
@immutable
class CorrectionTarget {
  const new(this.type, this.key, this.name);

  final CorrectionType type;
  final String key;
  final String name;

  String get id => '${type.name}:$key';

  @override
  bool operator ==(Object other) =>
      other is CorrectionTarget &&
      other.type == type &&
      other.key == key &&
      other.name == name;

  @override
  int get hashCode => Object.hash(type, key, name);
}

/// A confirmed correction: the entry is gone (closed, called off, lifted),
/// or [note] says what changed.
@immutable
class Correction {
  const new({required this.id, required this.isInactive, this.note});

  final String id;

  final bool isInactive;
  final String? note;
}

/// How the app finds an entry again, for corrections: sources give no ids.
String farmShopKey(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[\s.]'), '');

String vereinKey(String name) => farmShopKey(name);

String roadWorkKey(RoadWork w) => '${w.road}|${w.title}';

String eventKey(TownEvent e) => '${e.title}|${e.start.toIso8601String()}';

/// A report waiting for confirmation, as another user sent it.
@immutable
class PendingReport {
  const new({required this.id, required this.kind, required this.payload});

  final String id;
  final ReportKind kind;

  /// The checked fields (`title`, `date`, `place` …), see community.ts.
  final Map<String, Object?> payload;

  String? text(String key) => switch (payload[key]) {
    final String v when v.isNotEmpty => v,
    _ => null,
  };
}

/// A correction another user sent that still waits for votes.
@immutable
class OpenCorrection {
  const new({required this.id, required this.isInactive, this.note});

  final String id;

  /// Gone (closed, called off, lifted) rather than changed.
  final bool isInactive;
  final String? note;
}

/// Reads `/reports/open-corrections.json`, by [CorrectionTarget.id].
Map<String, OpenCorrection> parseOpenCorrections(Object? json) => {
  if (json case {'corrections': final List<Object?> list})
    for (final c in list.whereType<Map<String, Object?>>())
      if ((c['id'], c['type'], c['key']) case (
        final String id,
        final String type,
        final String key,
      ))
        '$type:$key': OpenCorrection(
          id: id,
          isInactive: c['change'] == 'inactive',
          note: _text(c['note']),
        ),
};

/// What users reported and others confirmed.
@immutable
class CommunityData {
  const new({
    this.events = const [],
    this.roadWorks = const [],
    this.vereine = const [],
    this.farmShops = const [],
    this.corrections = const {},
  });

  final List<TownEvent> events;
  final List<RoadWork> roadWorks;
  final List<Verein> vereine;
  final List<FarmShop> farmShops;

  /// By [CorrectionTarget.id]; the newest wins.
  final Map<String, Correction> corrections;

  Correction? correctionOf(CorrectionType type, String key) =>
      corrections['${type.name}:$key'];

  bool isInactive(CorrectionType type, String key) =>
      correctionOf(type, key)?.isInactive ?? false;

  /// Without the reports this device has [hidden].
  CommunityData without(Set<String> hidden) => hidden.isEmpty
      ? this
      : CommunityData(
          events: [
            for (final e in events)
              if (!hidden.contains(e.reportId)) e,
          ],
          roadWorks: [
            for (final w in roadWorks)
              if (!hidden.contains(w.reportId)) w,
          ],
          vereine: [
            for (final v in vereine)
              if (!hidden.contains(v.reportId)) v,
          ],
          farmShops: [
            for (final s in farmShops)
              if (!hidden.contains(s.reportId)) s,
          ],
          corrections: {
            for (final MapEntry(:key, :value) in corrections.entries)
              if (!hidden.contains(value.id)) key: value,
          },
        );
}

String? _text(Object? v) => v is String && v.isNotEmpty ? v : null;

Uri? _https(Object? v) => switch (_text(v)) {
  final String s when s.startsWith('https://') => Uri.tryParse(s),
  _ => null,
};

/// Reads `/community.json`; null when it is not one.
CommunityData? parseCommunity(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final items = json['items'];
  if (items is! List<Object?>) return null;
  final events = <TownEvent>[];
  final works = <RoadWork>[];
  final vereine = <Verein>[];
  final farmShops = <FarmShop>[];
  final corrections = <String, Correction>{};
  for (final item in items.whereType<Map<String, Object?>>()) {
    final (id, p) = (_text(item['id']), item['payload']);
    if (id == null || p is! Map<String, Object?>) continue;
    final ortsteil = _text(p['ortsteil']);
    switch (item['kind']) {
      case 'event':
        final day = CalendarDate.tryParse(p['date']);
        final title = _text(p['title']);
        if (day == null || title == null) continue;
        final time = _text(p['time'])?.split(':').map(int.tryParse).toList();
        events.add(
          TownEvent(
            title: title,
            kind: EventKind.event,
            start: switch (time) {
              [final int h, final int m] => day.atLocal(h, m),
              _ => day.atLocal(),
            },
            isAllDay: time == null,
            place: _text(p['place']),
            url: _https(p['url']),
            ortsteile: [?ortsteil],
            reportId: id,
          ),
        );
      case 'roadwork':
        final place = _text(p['place']);
        if (place == null) continue;
        works.add(
          RoadWork(
            road: 'Kalkar',
            title: place,
            distanceKm: 0,
            isClosure: p['closed'] == true,
            end: CalendarDate.tryParse(p['until']),
            details: _text(p['note']),
            reportId: id,
            ortsteile: [?ortsteil],
          ),
        );
      case 'verein':
        final name = _text(p['name']);
        if (name == null) continue;
        final url = _https(p['url']);
        vereine.add(
          Verein(
            name: name,
            page: url ?? Uri.https('www.kalkar.de', '/vereine'),
            website: url,
            category: _text(p['category']),
            ortsteile: [?ortsteil],
            reportId: id,
          ),
        );
      case 'hofladen':
        if (parseFarmShop(p, reportId: id) case final FarmShop shop) {
          farmShops.add(shop);
        }
      case 'correction':
        if ((p['target'], p['change']) case (
          {'type': final String type, 'key': final String key},
          final String change,
        )) {
          // The backend lists the newest first.
          corrections.putIfAbsent(
            '$type:$key',
            () => Correction(
              id: id,
              isInactive: change == 'inactive',
              note: _text(p['note']),
            ),
          );
        }
    }
  }
  return CommunityData(
    events: List.unmodifiable(events),
    roadWorks: List.unmodifiable(works),
    vereine: List.unmodifiable(vereine),
    farmShops: List.unmodifiable(farmShops),
    corrections: Map.unmodifiable(corrections),
  );
}

PendingReport? _pending(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final r = json['report'];
  if (r is! Map<String, Object?>) return null;
  return switch ((
    r['id'],
    ReportKind.values.asNameMap()[r['kind']],
    r['payload'],
  )) {
    (final String id, final ReportKind kind, final Map<String, Object?> p) =>
      PendingReport(id: id, kind: kind, payload: p),
    _ => null,
  };
}

/// The device's random id for reports and votes; the backend keeps only
/// its hash. Made on first use, on the device only.
abstract interface class DeviceIdRepository {
  Future<String> id();
}

final class PrefsDeviceIdRepository implements DeviceIdRepository {
  new(this._prefs, [Random? random]) : _random = random ?? Random.secure();

  static const _key = 'community.device';

  final SharedPreferencesAsync _prefs;
  final Random _random;

  @override
  Future<String> id() async {
    final stored = await _prefs.getString(_key);
    if (stored != null) return stored;
    final hex = [
      for (var i = 0; i < 16; i++)
        _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    final id = [
      hex.substring(0, 8),
      hex.substring(8, 12),
      hex.substring(12, 16),
      hex.substring(16, 20),
      hex.substring(20),
    ].join('-');
    await _prefs.setString(_key, id);
    return id;
  }
}

final deviceIdRepositoryProvider = Provider<DeviceIdRepository>(
  (ref) => PrefsDeviceIdRepository(SharedPreferencesAsync()),
);

abstract interface class CommunityRepository {
  /// Sends a report; a [StatusFailure] 429 when the day's limit is used up,
  /// 400 when the backend refuses a field.
  Future<Result<void, FetchFailure>> submit(
    ReportKind kind,
    Map<String, Object?> payload,
  );

  /// A random report of [kinds] for this device to check; null when none.
  Future<Result<PendingReport?, FetchFailure>> nextReview(
    Set<ReportKind> kinds,
  );

  Future<Result<void, FetchFailure>> vote(String id, {required bool confirms});

  /// Marks an entry as inappropriate; a [StatusFailure] 429 when the day's
  /// limit is used up.
  Future<Result<void, FetchFailure>> flag(String id, FlagReason reason);

  Future<Result<CommunityData, FetchFailure>> approved();

  /// Corrections still to check, by target.
  Future<Result<Map<String, OpenCorrection>, FetchFailure>> openCorrections();
}

final class ApiCommunityRepository implements CommunityRepository {
  new(this._client, this._device);

  final http.Client _client;
  final DeviceIdRepository _device;

  @override
  Future<Result<void, FetchFailure>> submit(
    ReportKind kind,
    Map<String, Object?> payload,
  ) async => switch (await postJson(_client, kalkarApi('/reports'), {
    'device': await _device.id(),
    'kind': kind.name,
    'payload': payload,
  })) {
    Ok() => const Ok(null),
    Err(:final failure) => Err(failure),
  };

  @override
  Future<Result<PendingReport?, FetchFailure>> nextReview(
    Set<ReportKind> kinds,
  ) async {
    final uri = kalkarApi('/reports/review').replace(
      queryParameters: {
        'device': await _device.id(),
        'kinds': kinds.map((k) => k.name).join(','),
      },
    );
    return switch (await fetchJson(_client, uri)) {
      Ok(:final value) => Ok(_pending(value)),
      Err(:final failure) => Err(failure),
    };
  }

  @override
  Future<Result<void, FetchFailure>> vote(
    String id, {
    required bool confirms,
  }) async => switch (await postJson(_client, kalkarApi('/reports/vote'), {
    'device': await _device.id(),
    'id': id,
    'confirms': confirms,
  })) {
    Ok() => const Ok(null),
    Err(:final failure) => Err(failure),
  };

  @override
  Future<Result<void, FetchFailure>> flag(String id, FlagReason reason) async =>
      switch (await postJson(_client, kalkarApi('/reports/flag'), {
        'device': await _device.id(),
        'id': id,
        'reason': reason.name,
      })) {
        Ok() => const Ok(null),
        Err(:final failure) => Err(failure),
      };

  @override
  Future<Result<Map<String, OpenCorrection>, FetchFailure>>
  openCorrections() async => switch (await fetchJson(
    _client,
    kalkarApi('/reports/open-corrections.json'),
  )) {
    Ok(:final value) => Ok(parseOpenCorrections(value)),
    Err(:final failure) => Err(failure),
  };

  @override
  Future<Result<CommunityData, FetchFailure>> approved() async =>
      switch (await fetchJson(_client, kalkarApi('/community.json'))) {
        Ok(:final value) => switch (parseCommunity(value)) {
          final CommunityData data => Ok(data),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

final communityRepositoryProvider = Provider<CommunityRepository>(
  (ref) => ApiCommunityRepository(
    ref.watch(httpClientProvider),
    ref.watch(deviceIdRepositoryProvider),
  ),
);

/// The reports of others this device does not want to see, by id. On the
/// device only.
abstract interface class HiddenReportsRepository {
  Future<Set<String>> load();

  Future<void> save(Set<String> ids);
}

final class PrefsHiddenReportsRepository implements HiddenReportsRepository {
  new(this._prefs);

  static const _key = 'community.hidden';

  final SharedPreferencesAsync _prefs;

  @override
  Future<Set<String>> load() async => {...?await _prefs.getStringList(_key)};

  @override
  Future<void> save(Set<String> ids) =>
      _prefs.setStringList(_key, ids.toList());
}

final hiddenReportsRepositoryProvider = Provider<HiddenReportsRepository>(
  (ref) => PrefsHiddenReportsRepository(SharedPreferencesAsync()),
);

class HiddenReportsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    try {
      return await ref.watch(hiddenReportsRepositoryProvider).load();
    } on Object {
      // A browser that blocks site data; the entries matter more.
      return const {};
    }
  }

  Future<void> hide(String id) async => await _set({...await future, id});

  Future<void> showAll() => _set(const {});

  Future<void> _set(Set<String> ids) async {
    state = AsyncData(ids);
    await ref.read(hiddenReportsRepositoryProvider).save(ids);
  }
}

final hiddenReportsProvider =
    AsyncNotifierProvider<HiddenReportsNotifier, Set<String>>(
      HiddenReportsNotifier.new,
    );

/// Whether this device hides the report with an id.
final ProviderFamily<bool, String> isReportHiddenProvider =
    Provider.family<bool, String>(
      (ref, id) =>
          ref.watch(hiddenReportsProvider).value?.contains(id) ?? false,
    );

/// The confirmed reports without those hidden on this device; empty when
/// the backend does not answer, so the pages never wait on them.
final communityProvider = FutureProvider<CommunityData>((ref) async {
  // Both watched before the first wait, so neither is lost.
  final all = ref.watch(_approvedProvider.future);
  final hidden = ref.watch(hiddenReportsProvider.future);
  return (await all).without(await hidden);
});

final _approvedProvider = FutureProvider<CommunityData>((ref) async {
  final result = await ref.watch(communityRepositoryProvider).approved();
  return switch (result) {
    Ok(:final value) => value,
    Err() => const CommunityData(),
  };
});

/// The question "Is this right?" for one report.
sealed class ReviewState {
  const new();
}

/// Nothing to ask (none waiting, the backend silent, or dismissed).
final class NoReview extends ReviewState {
  const new();
}

final class AskReview extends ReviewState {
  const new(this.report);

  final PendingReport report;
}

/// Answered; says thanks until the page is left.
final class ThankedReview extends ReviewState {
  const new();
}

/// Asks for one report of [kinds] per visit of a page.
abstract class ReviewNotifier extends AsyncNotifier<ReviewState> {
  Set<ReportKind> get kinds;

  @override
  Future<ReviewState> build() async {
    final result = await ref
        .watch(communityRepositoryProvider)
        .nextReview(kinds);
    return switch (result) {
      Ok(value: final PendingReport report) => AskReview(report),
      _ => const NoReview(),
    };
  }

  /// Sends the answer; null skips the report ("I don't know").
  Future<void> answer({bool? confirms}) async {
    final current = state.value;
    if (current is! AskReview) return;
    if (confirms == null) {
      state = const AsyncData(NoReview());
      return;
    }
    state = const AsyncData(ThankedReview());
    await ref
        .read(communityRepositoryProvider)
        .vote(current.report.id, confirms: confirms);
  }
}

class EventReviewNotifier extends ReviewNotifier {
  @override
  Set<ReportKind> get kinds => const {
    ReportKind.event,
    ReportKind.verein,
    ReportKind.hofladen,
    ReportKind.correction,
  };
}

class RoadReviewNotifier extends ReviewNotifier {
  @override
  Set<ReportKind> get kinds => const {ReportKind.roadwork};
}

final AsyncNotifierProvider<EventReviewNotifier, ReviewState>
eventReviewProvider =
    AsyncNotifierProvider.autoDispose<EventReviewNotifier, ReviewState>(
      EventReviewNotifier.new,
    );

final AsyncNotifierProvider<RoadReviewNotifier, ReviewState>
roadReviewProvider =
    AsyncNotifierProvider.autoDispose<RoadReviewNotifier, ReviewState>(
      RoadReviewNotifier.new,
    );

/// The corrections still to check; empty when the backend does not answer
/// (the entries then just do not ask).
final openCorrectionsProvider = FutureProvider<Map<String, OpenCorrection>>((
  ref,
) async {
  final result = await ref.watch(communityRepositoryProvider).openCorrections();
  return switch (result) {
    Ok(:final value) => value,
    Err() => const {},
  };
});

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';
import 'package:kalkar_kompakt/features/local/local_info.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class LocalInfoRepository {
  Future<Result<LocalInfo, FetchFailure>> load();
}

/// Ortsteile, churches, markets and clubs bundled with the app, from the
/// research of 26 October 2026 (sources in the file).
final class SeedLocalInfoRepository implements LocalInfoRepository {
  new(this._bundle);

  static const path = 'assets/seed/ortsteile.json';

  final AssetBundle _bundle;

  @override
  Future<Result<LocalInfo, FetchFailure>> load() async =>
      switch (await loadSeedJson(_bundle, path)) {
        Ok(:final value) => switch (parseLocalInfo(value)) {
          final LocalInfo info => Ok(info),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

/// Reads the seed format; null when it is not one.
LocalInfo? parseLocalInfo(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final ortsteile = [
    for (final o in _maps(json['ortsteile']))
      if ((o['id'], o['name']) case (final String id, final String name))
        Ortsteil(id: id, name: name),
  ];
  final page = _uri(json['vereinePage']);
  if (ortsteile.isEmpty || page == null) return null;
  final services = json['services'];
  final catholic = services is Map<String, Object?>
      ? _uri(services['catholic'])
      : null;
  final protestant = services is Map<String, Object?>
      ? _uri(services['protestant'])
      : null;
  return LocalInfo(
    ortsteile: List.unmodifiable(ortsteile),
    parishes: List.unmodifiable([
      for (final p in _maps(json['parishes']))
        if (p['name'] case final String name)
          Parish(
            name: name,
            website: _uri(p['website']),
            office: _text(p['office']),
            // The two Catholic parishes share one page of service times;
            // the Protestant one has its plan on its homepage.
            services: name.startsWith('Kath.')
                ? catholic
                : name.startsWith('Evangelische')
                ? protestant
                : null,
            churches: List.unmodifiable([
              for (final c in _maps(p['churches']))
                if (c['name'] case final String churchName)
                  Church(
                    name: churchName,
                    ortsteil: _text(c['ortsteil']),
                    address: _text(c['address']),
                  ),
            ]),
          ),
    ]),
    markets: List.unmodifiable([
      for (final m in _maps(json['markets']))
        if ((m['name'], m['ortsteil'], _uri(m['source'])) case (
          final String name,
          final String ortsteil,
          final Uri source,
        ))
          Market(
            name: name,
            ortsteil: ortsteil,
            source: source,
            when: _text(m['when']),
            time: _text(m['time']),
            place: _text(m['place']),
            note: _text(m['note']),
          ),
    ]),
    places: Map.unmodifiable({
      if (json['places'] case final Map<String, Object?> places)
        for (final MapEntry(:key, :value) in places.entries)
          if (value case {
            'items': final List<Object?> items,
            'source': final String source,
          })
            key: Places(
              items: List.unmodifiable(items.whereType<String>()),
              source: Uri.parse(source),
            ),
    }),
    vereine: List.unmodifiable([
      for (final v in _maps(json['vereine']))
        if ((v['name'], _uri(v['page'])) case (
          final String name,
          final Uri page,
        ))
          Verein(
            name: name,
            page: page,
            category: _text(v['category']),
            ortsteile: List.unmodifiable(
              v['ortsteile'] is List<Object?>
                  ? (v['ortsteile']! as List<Object?>).whereType<String>()
                  : const <String>[],
            ),
            website: _uri(v['website']),
            email: _text(v['email']),
          ),
    ]),
    vereinePage: page,
  );
}

Iterable<Map<String, Object?>> _maps(Object? v) =>
    v is List<Object?> ? v.whereType<Map<String, Object?>>() : const [];

String? _text(Object? v) => v is String && v.isNotEmpty ? v : null;

Uri? _uri(Object? v) => v is String && v.isNotEmpty ? Uri.tryParse(v) : null;

final localInfoRepositoryProvider = Provider<LocalInfoRepository>(
  (ref) => SeedLocalInfoRepository(ref.watch(assetBundleProvider)),
);

final localInfoProvider = FutureProvider<LocalInfo>((ref) async {
  final result = await ref.watch(localInfoRepositoryProvider).load();
  return switch (result) {
    Ok(:final value) => value,
    Err(:final failure) => throw failure,
  };
});

/// Street → Ortsteile, from the district's street table (open data).
final streetsProvider = FutureProvider<Map<String, List<String>>>((ref) async {
  final json = await loadSeedJson(
    ref.watch(assetBundleProvider),
    'assets/seed/streets.json',
  );
  return switch (json) {
    Ok(value: {'streets': final Map<String, Object?> streets}) => {
      for (final MapEntry(:key, :value) in streets.entries)
        if (value is List<Object?>) key: value.whereType<String>().toList(),
    },
    _ => const {},
  };
});

/// The Ortsteil of a street as the waste calendar writes it (`Gocher
/// Straße H-Nrn. 3 - 145`): the table's entry for the longest street name
/// it starts with, when that names exactly one Ortsteil.
String? ortsteilOfStreet(Map<String, List<String>> streets, String street) {
  final name = streets.keys
      .where((s) => street == s || street.startsWith('$s '))
      .fold<String?>(null, (a, b) => a == null || b.length > a.length ? b : a);
  final ids = name == null ? null : streets[name];
  return ids != null && ids.length == 1 ? ids.single : null;
}

/// The Ortsteil the user lives in; on the device only.
abstract interface class OrtsteilRepository {
  Future<String?> load();

  Future<void> save(String? id);
}

final class PrefsOrtsteilRepository implements OrtsteilRepository {
  new(this._prefs);

  static const _key = 'app.ortsteil';

  final SharedPreferencesAsync _prefs;

  @override
  Future<String?> load() => _prefs.getString(_key);

  @override
  Future<void> save(String? id) =>
      id == null ? _prefs.remove(_key) : _prefs.setString(_key, id);
}

final class InMemoryOrtsteilRepository implements OrtsteilRepository {
  new([this.stored]);

  String? stored;

  @override
  Future<String?> load() async => stored;

  @override
  Future<void> save(String? id) async => stored = id;
}

final ortsteilRepositoryProvider = Provider<OrtsteilRepository>(
  (ref) => PrefsOrtsteilRepository(SharedPreferencesAsync()),
);

/// The chosen Ortsteil's id; null for the whole town. Saves first.
class SelectedOrtsteilNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() => ref.read(ortsteilRepositoryProvider).load();

  Future<void> choose(String? id) async {
    await ref.read(ortsteilRepositoryProvider).save(id);
    if (ref.mounted) state = AsyncData(id);
  }
}

final selectedOrtsteilProvider =
    AsyncNotifierProvider<SelectedOrtsteilNotifier, String?>(
      SelectedOrtsteilNotifier.new,
    );

/// The chosen Ortsteil, resolved against the seed; null for the whole
/// town or while loading.
final currentOrtsteilProvider = Provider<Ortsteil?>((ref) {
  final id = ref.watch(selectedOrtsteilProvider).value;
  return ref.watch(localInfoProvider).value?.ortsteil(id);
});

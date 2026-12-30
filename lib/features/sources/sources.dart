import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';

/// Whether others may use the data of a source.
enum Reuse {
  /// An open licence.
  free,

  /// No open licence named, or an agreement is needed.
  ask,

  /// Made for this app.
  own,
}

typedef SourceTexts = ({String what, String way, String reuse});

class DataLicence {
  const new({required this.name, required this.use, this.nameEn, this.url});

  final String name;
  final String? nameEn;
  final Uri? url;
  final Reuse use;
}

class DataSource {
  const new({
    required this.name,
    required this.isLive,
    required this.licence,
    required this.url,
    required this.de,
    required this.en,
    this.nameEn,
    this.data,
  });

  final String name;
  final String? nameEn;

  /// Asked while the app runs; the others ship with it.
  final bool isLive;
  final DataLicence licence;
  final Uri url;

  /// The interface or download, when it is not at [url].
  final Uri? data;
  final SourceTexts de;
  final SourceTexts en;
}

class SourceGroup {
  const new({
    required this.id,
    required this.de,
    required this.en,
    required this.sources,
  });

  final String id;
  final String de;
  final String en;
  final List<DataSource> sources;
}

class SourceList {
  const new({required this.asOf, required this.groups});

  /// When the licences were last checked.
  final CalendarDate asOf;
  final List<SourceGroup> groups;
}

const sourcesPath = 'assets/seed/quellen.json';

/// Reads the bundled list. It is written by hand and checked by a test, so
/// a wrong entry throws instead of being skipped: a source must not go
/// missing silently.
SourceList parseSources(Object? json) {
  final root = json! as Map<String, Object?>;
  final licences = {
    for (final MapEntry(:key, :value) in _map(root['licences']).entries)
      key: _licence(_map(value)),
  };
  return SourceList(
    asOf: CalendarDate.tryParse(root['asOf'])!,
    groups: [
      for (final g in _maps(root['groups']))
        SourceGroup(
          id: g['id']! as String,
          de: g['de']! as String,
          en: g['en']! as String,
          sources: [
            for (final s in _maps(g['sources']))
              DataSource(
                name: s['name']! as String,
                nameEn: s['name_en'] as String?,
                isLive: s['live']! as bool,
                licence: licences[s['licence']]!,
                url: Uri.parse(s['url']! as String),
                data: _uri(s['data']),
                de: _texts(_map(s['de'])),
                en: _texts(_map(s['en'])),
              ),
          ],
        ),
    ],
  );
}

Map<String, Object?> _map(Object? v) => v! as Map<String, Object?>;

Iterable<Map<String, Object?>> _maps(Object? v) =>
    (v! as List<Object?>).cast<Map<String, Object?>>();

Uri? _uri(Object? v) => v is String ? Uri.parse(v) : null;

DataLicence _licence(Map<String, Object?> l) => DataLicence(
  name: l['name']! as String,
  nameEn: l['name_en'] as String?,
  url: _uri(l['url']),
  use: Reuse.values.byName(l['use']! as String),
);

SourceTexts _texts(Map<String, Object?> t) => (
  what: t['what']! as String,
  way: t['way']! as String,
  reuse: t['reuse']! as String,
);

final sourcesProvider = FutureProvider<SourceList>(
  (ref) async =>
      switch (await loadSeedJson(ref.watch(assetBundleProvider), sourcesPath)) {
        Ok(:final value) => parseSources(value),
        Err(:final failure) => throw FormatException('$sourcesPath: $failure'),
      },
);

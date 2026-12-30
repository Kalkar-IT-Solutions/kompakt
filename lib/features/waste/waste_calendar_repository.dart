import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';
import 'package:kalkar_kompakt/features/waste/waste_calendar.dart';

/// The waste calendar of Kalkar.
abstract interface class WasteCalendarRepository {
  Future<Result<WasteCalendar, FetchFailure>> load();
}

/// The calendar bundled with the app, taken from the collector's published
/// calendar (see `sources` in the file). Later an iCal feed or API.
final class SeedWasteCalendarRepository implements WasteCalendarRepository {
  new(this._bundle);

  static const path = 'assets/seed/waste.json';

  final AssetBundle _bundle;

  @override
  Future<Result<WasteCalendar, FetchFailure>> load() async =>
      switch (await loadSeedJson(_bundle, path)) {
        Ok(:final value) => switch (parseWasteCalendar(value)) {
          final WasteCalendar calendar => Ok(calendar),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

/// Reads the seed format; null when it is not one. Collections that name
/// an unknown district or type are dropped.
WasteCalendar? parseWasteCalendar(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final validFrom = CalendarDate.tryParse(json['validFrom']);
  final validTo = CalendarDate.tryParse(json['validTo']);
  final districts = _list(json['districts']).map(_district).nonNulls.toList();
  final types = _list(json['types']).map(_type).nonNulls.toList();
  if (validFrom == null || validTo == null || districts.isEmpty) return null;
  final districtIds = {for (final d in districts) d.id};
  final typeIds = {for (final t in types) t.id};
  final collections = [
    for (final c in _list(json['collections']))
      if ((c['district'], c['type'], CalendarDate.tryParse(c['date']))
          case (
            final String district,
            final String type,
            final CalendarDate date,
          )
          when districtIds.contains(district) && typeIds.contains(type))
        (districtId: district, typeId: type, date: date),
  ];
  return WasteCalendar(
    validFrom: validFrom,
    validTo: validTo,
    districts: List.unmodifiable(districts),
    types: List.unmodifiable(types),
    collections: List.unmodifiable(collections),
    calendarUrl: switch (json['calendarUrl']) {
      final String url => Uri.tryParse(url),
      _ => null,
    },
    sources: List.unmodifiable(_strings(json['source'] ?? json['sources'])),
  );
}

Iterable<Map<String, Object?>> _list(Object? value) =>
    value is List<Object?> ? value.whereType<Map<String, Object?>>() : const [];

List<String> _strings(Object? value) => switch (value) {
  final String s => [s],
  final List<Object?> l => l.whereType<String>().toList(),
  _ => const [],
};

WasteDistrict? _district(Map<String, Object?> d) =>
    switch ((d['id'], d['name'])) {
      (final String id, final String name) => WasteDistrict(
        id: id,
        name: name,
        nameEn: _optional(d['name_en']),
        areas: List.unmodifiable(_strings(d['areas'])),
      ),
      _ => null,
    };

WasteType? _type(Map<String, Object?> t) => switch ((t['id'], t['name'])) {
  (final String id, final String name) => WasteType(
    id: id,
    name: name,
    nameEn: _optional(t['name_en']),
    isOptional: t['optional'] == true,
  ),
  _ => null,
};

final wasteCalendarRepositoryProvider = Provider<WasteCalendarRepository>(
  (ref) => SeedWasteCalendarRepository(ref.watch(assetBundleProvider)),
);

String? _optional(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

import 'package:flutter/foundation.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';

/// A kind of waste the collector picks up (Restmüll, Papier …).
@immutable
class WasteType {
  const new({
    required this.id,
    required this.name,
    this.nameEn,
    this.isOptional = false,
  });

  final String id;

  /// The collector's word, shown as is.
  final String name;

  /// The English word, when the seed has one.
  final String? nameEn;

  /// The name in [languageCode], German when there is no translation.
  String nameIn(String languageCode) {
    final en = nameEn;
    return languageCode == 'en' && en != null ? en : name;
  }

  /// Only some households need it (weekly containers, bins emptied every
  /// four weeks); hidden unless
  /// the user asks for it.
  final bool isOptional;

  @override
  bool operator ==(Object other) =>
      other is WasteType &&
      other.id == id &&
      other.name == name &&
      other.nameEn == nameEn &&
      other.isOptional == isOptional;

  @override
  int get hashCode => Object.hash(id, name, nameEn, isOptional);
}

/// A collection area of Kalkar with the places it covers.
@immutable
class WasteDistrict {
  const new({
    required this.id,
    required this.name,
    this.nameEn,
    this.areas = const [],
  });

  final String id;
  final String name;
  final String? nameEn;

  /// The name in [languageCode], German when there is no translation.
  String nameIn(String languageCode) {
    final en = nameEn;
    return languageCode == 'en' && en != null ? en : name;
  }

  /// Ortsteile or streets of this district.
  final List<String> areas;

  @override
  bool operator ==(Object other) =>
      other is WasteDistrict &&
      other.id == id &&
      other.name == name &&
      other.nameEn == nameEn &&
      listEquals(other.areas, areas);

  @override
  int get hashCode => Object.hash(id, name, nameEn, Object.hashAll(areas));
}

/// One day on which one or more kinds of waste are collected in a district.
@immutable
class WastePickup {
  const new({required this.date, required this.types});

  final CalendarDate date;

  /// In the calendar's order of types.
  final List<WasteType> types;

  @override
  bool operator ==(Object other) =>
      other is WastePickup &&
      other.date == date &&
      listEquals(other.types, types);

  @override
  int get hashCode => Object.hash(date, Object.hashAll(types));
}

/// The waste calendar of Kalkar for the period it was published for.
@immutable
class WasteCalendar {
  const new({
    required this.validFrom,
    required this.validTo,
    required this.districts,
    required this.types,
    required this.collections,
    this.sources = const [],
    this.calendarUrl,
  });

  final CalendarDate validFrom;
  final CalendarDate validTo;
  final List<WasteDistrict> districts;
  final List<WasteType> types;

  /// Days per district and type: `(district, type, date)`.
  final List<({String districtId, String typeId, CalendarDate date})>
  collections;

  /// Where the dates come from.
  final List<String> sources;

  /// The town's printed calendar, the binding source.
  final Uri? calendarUrl;

  WasteDistrict? district(String? id) =>
      districts.where((d) => d.id == id).firstOrNull;

  /// Whether any type is optional.
  bool get hasOptionalTypes => types.any((t) => t.isOptional);

  /// The pickups of [districtId] from [from] on, by day, at most [limit];
  /// optional types only with [includeOptional].
  List<WastePickup> pickups(
    String districtId, {
    required CalendarDate from,
    bool includeOptional = false,
    int? limit,
  }) {
    final hidden = {
      if (!includeOptional)
        for (final t in types)
          if (t.isOptional) t.id,
    };
    final byDay = <CalendarDate, Set<String>>{};
    for (final c in collections) {
      if (c.districtId != districtId ||
          c.date.isBefore(from) ||
          hidden.contains(c.typeId)) {
        continue;
      }
      byDay.putIfAbsent(c.date, () => {}).add(c.typeId);
    }
    final days = byDay.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    final picked = limit == null ? days : days.take(limit);
    return [
      for (final MapEntry(key: day, value: ids) in picked)
        WastePickup(
          date: day,
          types: [
            for (final t in types)
              if (ids.contains(t.id)) t,
          ],
        ),
    ];
  }

  /// Streets whose name contains [query] (case-insensitive) with their
  /// district, at most [limit]; nothing for fewer than two letters.
  List<({String street, WasteDistrict district})> findStreets(
    String query, {
    int limit = 6,
  }) {
    final needle = query.trim().toLowerCase();
    if (needle.length < 2) return const [];
    return [
      for (final d in districts)
        for (final street in d.areas)
          if (street.toLowerCase().contains(needle))
            (street: street, district: d),
    ]..sort((a, b) {
      // Streets that start with the query first, then alphabetical.
      final aStarts = a.street.toLowerCase().startsWith(needle) ? 0 : 1;
      final bStarts = b.street.toLowerCase().startsWith(needle) ? 0 : 1;
      return aStarts != bStarts
          ? aStarts - bStarts
          : a.street.compareTo(b.street);
    });
  }
}

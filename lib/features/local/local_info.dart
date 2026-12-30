import 'package:flutter/foundation.dart';

/// One of the thirteen Ortsteile of Kalkar.
@immutable
class Ortsteil {
  const new({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is Ortsteil && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// A church with the Ortsteil it stands in.
@immutable
class Church {
  const new({required this.name, this.ortsteil, this.address});

  final String name;
  final String? ortsteil;
  final String? address;

  @override
  bool operator ==(Object other) =>
      other is Church &&
      other.name == name &&
      other.ortsteil == ortsteil &&
      other.address == address;

  @override
  int get hashCode => Object.hash(name, ortsteil, address);
}

/// A parish and its churches; service times live on its own page.
@immutable
class Parish {
  const new({
    required this.name,
    required this.churches,
    this.website,
    this.office,
    this.services,
  });

  final String name;
  final List<Church> churches;
  final Uri? website;
  final String? office;

  /// Where the parish publishes its service times.
  final Uri? services;

  @override
  bool operator ==(Object other) =>
      other is Parish &&
      other.name == name &&
      listEquals(other.churches, churches) &&
      other.website == website &&
      other.office == office &&
      other.services == services;

  @override
  int get hashCode =>
      Object.hash(name, Object.hashAll(churches), website, office, services);
}

/// A market: a rule (`wöchentlich donnerstags`) or a date, in German as
/// the town writes it.
@immutable
class Market {
  const new({
    required this.name,
    required this.ortsteil,
    required this.source,
    this.when,
    this.time,
    this.place,
    this.note,
  });

  final String name;
  final String ortsteil;
  final String? when;
  final String? time;
  final String? place;
  final String? note;
  final Uri source;

  /// A weekly or monthly market, not a single one on a date (those are
  /// in the events).
  bool get isRegular => !RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(when ?? '');

  @override
  bool operator ==(Object other) =>
      other is Market &&
      other.name == name &&
      other.ortsteil == ortsteil &&
      other.when == when &&
      other.time == time &&
      other.place == place &&
      other.note == note &&
      other.source == source;

  @override
  int get hashCode =>
      Object.hash(name, ortsteil, when, time, place, note, source);
}

/// A club from the town's register. Only its own contacts, never a private
/// person's.
@immutable
class Verein {
  const new({
    required this.name,
    required this.page,
    this.category,
    this.ortsteile = const [],
    this.website,
    this.email,
    this.reportId,
  });

  final String name;

  /// Its entry on kalkar.de.
  final Uri page;
  final String? category;

  /// Empty: the whole town (or not known).
  final List<String> ortsteile;
  final Uri? website;
  final String? email;

  /// The id of the report it came from; null when a source has it.
  final String? reportId;

  /// Entered by users and confirmed by others, not on kalkar.de.
  bool get isReported => reportId != null;

  @override
  bool operator ==(Object other) =>
      other is Verein &&
      other.reportId == reportId &&
      other.name == name &&
      other.page == page &&
      other.category == category &&
      listEquals(other.ortsteile, ortsteile) &&
      other.website == website &&
      other.email == email;

  @override
  int get hashCode => Object.hash(
    name,
    page,
    category,
    Object.hashAll(ortsteile),
    website,
    email,
    reportId,
  );
}

/// Meeting places of an Ortsteil (library, community centre …), as the
/// town lists them.
@immutable
class Places {
  const new({required this.items, required this.source});

  final List<String> items;
  final Uri source;

  @override
  bool operator ==(Object other) =>
      other is Places &&
      listEquals(other.items, items) &&
      other.source == source;

  @override
  int get hashCode => Object.hash(Object.hashAll(items), source);
}

/// What the app knows about the Ortsteile.
@immutable
class LocalInfo {
  const new({
    required this.ortsteile,
    required this.parishes,
    required this.markets,
    required this.places,
    required this.vereine,
    required this.vereinePage,
  });

  final List<Ortsteil> ortsteile;
  final List<Parish> parishes;
  final List<Market> markets;
  final Map<String, Places> places;
  final List<Verein> vereine;
  final Uri vereinePage;

  Ortsteil? ortsteil(String? id) =>
      ortsteile.where((o) => o.id == id).firstOrNull;

  /// The churches in [ortsteilId] with their parish; all when null.
  List<(Church, Parish)> churchesIn(String? ortsteilId) => [
    for (final p in parishes)
      for (final c in p.churches)
        if (ortsteilId == null || c.ortsteil == ortsteilId) (c, p),
  ];

  List<Market> marketsIn(String? ortsteilId) => [
    for (final m in markets)
      if (ortsteilId == null || m.ortsteil == ortsteilId) m,
  ];

  /// The clubs of [ortsteilId]; all when null.
  List<Verein> vereineIn(String? ortsteilId) => [
    for (final v in vereine)
      if (ortsteilId == null || v.ortsteile.contains(ortsteilId)) v,
  ];
}

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/opening_hours.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/info/info_repository.dart';

/// How a farm sells, what kind of shop it is, or what kind of place to eat
/// and drink (shops and restaurants share the row and the map with the
/// farms).
enum FarmShopKind {
  hofladen,
  automat,
  selbstbedienung,
  saisonstand,
  hofcafe,
  supermarkt,
  baeckerei,
  metzgerei,
  drogerie,
  getraenkemarkt,
  dorfladen,
  restaurant,
  cafe,
  imbiss,
  kneipe,
  eiscafe,
  biergarten;

  /// A way a farm sells, as opposed to a shop in town.
  bool get isFarm => index <= hofcafe.index;

  /// A place to eat and drink.
  bool get isFood => index >= restaurant.index;
}

/// A farm shop, a self-service hut or a vending machine of a farm.
@immutable
class FarmShop {
  const new({
    required this.name,
    required this.kind,
    this.ortsteil,
    this.address,
    this.products = const [],
    this.hoursText,
    this.hours,
    this.isAlwaysOpen = false,
    this.season,
    this.website,
    this.instagram,
    this.facebook,
    this.phone,
    this.reportId,
    this.lat,
    this.lon,
  });

  final String name;
  final FarmShopKind kind;

  /// The Ortsteil's id; `umgebung` just outside Kalkar.
  final String? ortsteil;
  final String? address;

  /// What it sells (`Eier`, `Kartoffeln` …), in German as the farm says.
  final List<String> products;

  /// The opening hours as the farm words them.
  final String? hoursText;

  /// The same, structured for "open now"; null when they are not regular.
  final OpeningHours? hours;

  /// A machine or hut open day and night.
  final bool isAlwaysOpen;

  /// Whether it is open at [now], as far as its hours are known.
  bool isOpenAt(DateTime now) => isAlwaysOpen || hours?.stateAt(now) is OpenNow;

  /// When it sells (`April–Juni`), for seasonal stands.
  final String? season;

  final Uri? website;

  /// The place's own profiles; many small shops post their hours there.
  final Uri? instagram;
  final Uri? facebook;
  final String? phone;

  /// The id of the report it came from; null when a source has it.
  final String? reportId;

  /// Entered by users and confirmed by others.
  bool get isReported => reportId != null;

  /// Where it is, for the map; null when not known.
  final double? lat;
  final double? lon;

  /// `02824 1234` → `tel:+4928241234`; null for anything else.
  Uri? get phoneLink {
    final digits = phone?.replaceAll(RegExp('[^0-9+]'), '') ?? '';
    if (digits.startsWith('+')) return Uri.parse('tel:$digits');
    if (digits.startsWith('0') && digits.length > 5) {
      return Uri.parse('tel:+49${digits.substring(1)}');
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is FarmShop &&
      other.name == name &&
      other.kind == kind &&
      other.ortsteil == ortsteil &&
      other.address == address &&
      listEquals(other.products, products) &&
      other.hoursText == hoursText &&
      other.hours == hours &&
      other.isAlwaysOpen == isAlwaysOpen &&
      other.season == season &&
      other.website == website &&
      other.instagram == instagram &&
      other.facebook == facebook &&
      other.phone == phone &&
      other.reportId == reportId &&
      other.lat == lat &&
      other.lon == lon;

  @override
  int get hashCode => Object.hash(
    name,
    kind,
    ortsteil,
    address,
    Object.hashAll(products),
    hoursText,
    hours,
    isAlwaysOpen,
    season,
    website,
    instagram,
    facebook,
    phone,
    reportId,
    lat,
    lon,
  );
}

String? _text(Object? v) =>
    v is String && v.trim().isNotEmpty ? v.trim() : null;

Uri? _https(Object? v) => switch (_text(v)) {
  final String u when u.startsWith('https://') => Uri.tryParse(u),
  _ => null,
};

/// One shop of the seed or of a confirmed report; null without a name.
FarmShop? parseFarmShop(Map<String, Object?> s, {String? reportId}) {
  final name = _text(s['name']);
  if (name == null) return null;
  final products = s['products'];
  return FarmShop(
    name: name,
    kind: FarmShopKind.values.asNameMap()[s['kind']] ?? FarmShopKind.hofladen,
    ortsteil: _text(s['ortsteil']),
    address: _text(s['address']),
    products: List.unmodifiable([
      if (products is List<Object?>) ...products.whereType<String>(),
    ]),
    hoursText: _text(s['hoursText']),
    hours: parseOpeningHours(s['hours']),
    isAlwaysOpen: s['always'] == true,
    season: _text(s['season']),
    website: _https(s['website'] ?? s['url']),
    instagram: _https(s['instagram']),
    facebook: _https(s['facebook']),
    phone: _text(s['phone']),
    reportId: reportId,
    lat: (s['lat'] as num?)?.toDouble(),
    lon: (s['lon'] as num?)?.toDouble(),
  );
}

/// Reads `assets/seed/hoflaeden.json`; empty when it is not one.
List<FarmShop> parseFarmShops(Object? json) {
  if (json is! Map<String, Object?>) return const [];
  final shops = json['shops'];
  if (shops is! List<Object?>) return const [];
  return List.unmodifiable(
    shops.whereType<Map<String, Object?>>().map(parseFarmShop).nonNulls,
  );
}

/// Reads `assets/seed/geschaefte.json`: supermarkets, bakers, butchers,
/// the chemist and drinks shop; farm kinds there are a seed bug and left
/// out.
List<FarmShop> parseTownShops(Object? json) => List.unmodifiable(
  parseFarmShops(json).where((s) => !s.kind.isFarm && !s.kind.isFood),
);

/// Reads `assets/seed/gastro.json`: restaurants, cafés, snack bars, pubs;
/// other kinds there are a seed bug and left out.
List<FarmShop> parseFoodPlaces(Object? json) =>
    List.unmodifiable(parseFarmShops(json).where((s) => s.kind.isFood));

/// The shops of the town, by name; a shop confirmed as closed is left out.
final townShopsProvider = FutureProvider<List<FarmShop>>(
  (ref) => _seedPlaces(ref, 'assets/seed/geschaefte.json', parseTownShops),
);

/// The places to eat and drink, by name; one confirmed as closed is left
/// out.
final foodPlacesProvider = FutureProvider<List<FarmShop>>(
  (ref) => _seedPlaces(ref, 'assets/seed/gastro.json', parseFoodPlaces),
);

Future<List<FarmShop>> _seedPlaces(
  Ref ref,
  String path,
  List<FarmShop> Function(Object?) parse,
) async {
  final bundle = ref.watch(assetBundleProvider);
  final seed = switch (await loadSeedJson(bundle, path)) {
    Ok(:final value) => parse(value),
    Err() => const <FarmShop>[],
  };
  final community = await ref.watch(communityProvider.future);
  return seed
      .where(
        (s) =>
            !community.isInactive(CorrectionType.hofladen, farmShopKey(s.name)),
      )
      .toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

/// The farm shops of the seed and the confirmed reports, by name; a report
/// with the name of a known shop is left out, and so is a shop confirmed
/// as closed.
final farmShopsProvider = FutureProvider<List<FarmShop>>((ref) async {
  final bundle = ref.watch(assetBundleProvider);
  final seed = switch (await loadSeedJson(
    bundle,
    'assets/seed/hoflaeden.json',
  )) {
    Ok(:final value) => parseFarmShops(value),
    Err() => const <FarmShop>[],
  };
  final community = await ref.watch(communityProvider.future);
  final known = {for (final s in seed) farmShopKey(s.name)};
  return [
        ...seed,
        for (final r in community.farmShops)
          if (!known.contains(farmShopKey(r.name))) r,
      ]
      .where(
        (s) =>
            !community.isInactive(CorrectionType.hofladen, farmShopKey(s.name)),
      )
      .toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
});

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/core/seed_assets.dart';
import 'package:kalkar_kompakt/features/info/info_screen.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:material_ui/material_ui.dart';

/// A public car park from OpenStreetMap. Where it is, not how full: nobody
/// in Kalkar publishes that.
@immutable
class ParkingPlace {
  const new({
    required this.ortsteil,
    required this.lat,
    required this.lon,
    this.ref,
    this.name,
    this.street,
    this.spaces,
    this.hasFee,
    this.disabledSpaces,
  });

  /// The Ortsteil's id.
  final String ortsteil;
  final double lat;
  final double lon;

  /// The number on the town's signs (`P3`).
  final String? ref;
  final String? name;

  /// The nearest named road.
  final String? street;
  final int? spaces;

  /// Null when OSM does not say.
  final bool? hasFee;
  final int? disabledSpaces;

  Uri get map => Uri.https('www.openstreetmap.org', '/', {
    'mlat': '$lat',
    'mlon': '$lon',
  }).replace(fragment: 'map=18/$lat/$lon');

  @override
  bool operator ==(Object other) =>
      other is ParkingPlace &&
      other.ortsteil == ortsteil &&
      other.lat == lat &&
      other.lon == lon &&
      other.ref == ref &&
      other.name == name &&
      other.street == street &&
      other.spaces == spaces &&
      other.hasFee == hasFee &&
      other.disabledSpaces == disabledSpaces;

  @override
  int get hashCode => Object.hash(
    ortsteil,
    lat,
    lon,
    ref,
    name,
    street,
    spaces,
    hasFee,
    disabledSpaces,
  );
}

/// Reads `assets/seed/parking.json`; entries without a place are skipped.
List<ParkingPlace> parseParking(Object? json) => [
  if (json case {'parking': final List<Object?> list})
    for (final p in list.whereType<Map<String, Object?>>())
      if ((p['ortsteil'], p['lat'], p['lon']) case (
        final String ortsteil,
        final num lat,
        final num lon,
      ))
        ParkingPlace(
          ortsteil: ortsteil,
          lat: lat.toDouble(),
          lon: lon.toDouble(),
          ref: p['ref'] as String?,
          name: p['name'] as String?,
          street: p['street'] as String?,
          spaces: (p['spaces'] as num?)?.toInt(),
          hasFee: p['fee'] as bool?,
          disabledSpaces: (p['disabledSpaces'] as num?)?.toInt(),
        ),
];

/// The bundled car parks, town centre first; empty when the seed is broken.
final parkingProvider = FutureProvider<List<ParkingPlace>>((ref) async {
  final bundle = ref.watch(assetBundleProvider);
  return switch (await loadSeedJson(bundle, 'assets/seed/parking.json')) {
    Ok(:final value) => parseParking(value),
    Err() => const [],
  };
});

/// "Parken" on the info page: the car parks of the chosen Ortsteil, else
/// those in the town centre, each with what OSM knows and a map link.
class ParkingSection extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final all = ref.watch(parkingProvider).value ?? const <ParkingPlace>[];
    if (all.isEmpty) return const SizedBox.shrink();
    final ortsteil = ref.watch(currentOrtsteilProvider);
    final here = [
      for (final p in all)
        if (p.ortsteil == ortsteil?.id) p,
    ];
    final shown = here.isNotEmpty
        ? here
        : [
            for (final p in all)
              if (p.ortsteil == 'kalkar') p,
          ];
    return Fold(
      title: l10n.parkingTitle,
      brief: '${shown.length}',
      rows: [
        if (ortsteil != null && ortsteil.id != 'kalkar' && here.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
            child: HorizontStatusLine(
              HorizontStatus.info,
              l10n.parkingNoneIn(ortsteil.name),
            ),
          ),
        for (final p in shown) FactRow(fact: _fact(p, l10n)),
        MetaText(
          l10n.parkingSource,
          padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
        ),
      ],
    );
  }

  /// `P3` | `Jan-Joest-Straße · 25 Plätze · kostenlos`.
  static Fact _fact(ParkingPlace p, AppLocalizations l10n) => Fact(
    term: p.ref ?? p.name ?? l10n.parkingPlace,
    value: [
      if (p.ref != null && p.name != null) p.name!,
      ?p.street,
      if (p.spaces case final int n) l10n.parkingSpaces(n),
      if (p.hasFee == true) l10n.parkingFee,
      if (p.hasFee == false) l10n.parkingFree,
      if (p.disabledSpaces case final int n when n > 0) l10n.parkingDisabled(n),
    ].join(horizontMetaSeparator),
    link: p.map,
  );
}

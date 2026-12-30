import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/kalkar_api.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/info/info_screen.dart';
import 'package:kalkar_kompakt/features/info/town_info.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/blocks.dart';
import 'package:material_ui/material_ui.dart';

/// A pharmacy on emergency duty from 9:00 on [day] to 9:00 the next day.
@immutable
class DutyPharmacy {
  const new({
    required this.name,
    required this.address,
    required this.day,
    required this.distanceKm,
    this.phone,
  });

  final String name;
  final String address;
  final String? phone;
  final CalendarDate day;
  final int distanceKm;

  /// `02821/18175` → `tel:+49282118175`; null for anything else.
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
      other is DutyPharmacy &&
      other.name == name &&
      other.address == address &&
      other.phone == phone &&
      other.day == day &&
      other.distanceKm == distanceKm;

  @override
  int get hashCode => Object.hash(name, address, phone, day, distanceKm);
}

/// Reads the backend's `/pharmacies.json`; null when it is not one.
List<DutyPharmacy>? parsePharmacies(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final list = json['pharmacies'];
  if (list is! List<Object?>) return null;
  return List.unmodifiable([
    for (final p in list.whereType<Map<String, Object?>>())
      if ((
            p['name'],
            p['address'],
            CalendarDate.tryParse(p['day']),
            p['distanceKm'],
          )
          case (
            final String name,
            final String address,
            final CalendarDate day,
            final num km,
          ))
        DutyPharmacy(
          name: name,
          address: address,
          day: day,
          distanceKm: km.round(),
          phone: switch (p['phone']) {
            final String phone when phone.isNotEmpty => phone,
            _ => null,
          },
        ),
  ]);
}

abstract interface class PharmaciesRepository {
  Future<Result<List<DutyPharmacy>, FetchFailure>> onDuty();
}

/// The Apothekerkammer Nordrhein's duty plan, read by the backend.
final class ApiPharmaciesRepository implements PharmaciesRepository {
  new(this._client);

  final http.Client _client;

  @override
  Future<Result<List<DutyPharmacy>, FetchFailure>> onDuty() async =>
      switch (await fetchJson(_client, kalkarApi('/pharmacies.json'))) {
        Ok(:final value) => switch (parsePharmacies(value)) {
          final List<DutyPharmacy> list => Ok(list),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

final pharmaciesRepositoryProvider = Provider<PharmaciesRepository>(
  (ref) => ApiPharmaciesRepository(ref.watch(httpClientProvider)),
);

/// The pharmacies on duty nearest Kalkar; null while loading or when the
/// backend does not answer (the phone number in the emergency facts stays).
final pharmaciesProvider = FutureProvider<List<DutyPharmacy>?>((ref) async {
  final result = await ref.watch(pharmaciesRepositoryProvider).onDuty();
  return switch (result) {
    Ok(:final value) => value,
    Err() => null,
  };
});

/// Under the emergency numbers: the pharmacies on duty now, each with its
/// address and a call link.
class PharmaciesOnDuty extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final list = ref.watch(pharmaciesProvider).value;
    if (list == null || list.isEmpty) return const SizedBox.shrink();
    return Fold(
      title: l10n.pharmaciesTitle,
      brief: list.first.name,
      rows: [
        for (final p in list)
          FactRow(
            fact: Fact(
              term: l10n.roadDistance(p.distanceKm),
              value: [p.name, p.address, ?p.phone].join('\n'),
              link: p.phoneLink,
            ),
          ),
        MetaText(
          l10n.pharmaciesSource,
          padding: const EdgeInsets.symmetric(vertical: HzSpace.s12),
        ),
      ],
    );
  }
}

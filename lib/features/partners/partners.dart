import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:http/http.dart' as http;
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/fetch_failure.dart';
import 'package:kalkar_kompakt/core/json_fetch.dart';
import 'package:kalkar_kompakt/core/kalkar_api.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';

/// The places on the pages where a local business can appear.
enum PartnerSlot { home, weather, waste, events, info }

/// A local business in a slot, always shown as „Anzeige“.
@immutable
class Partner {
  const new({
    required this.id,
    required this.name,
    required this.text,
    required this.url,
    required this.slots,
    this.textEn,
    this.ortsteile = const [],
    this.from,
    this.until,
  });

  final String id;
  final String name;
  final String text;
  final String? textEn;
  final Uri url;
  final Set<PartnerSlot> slots;

  /// Empty: everywhere; otherwise only for people who chose one of them.
  final List<String> ortsteile;
  final CalendarDate? from;
  final CalendarDate? until;

  String textIn(String languageCode) {
    final en = textEn;
    return languageCode == 'en' && en != null ? en : text;
  }

  bool isRunningOn(CalendarDate day) {
    final start = from;
    final end = until;
    return (start == null || !day.isBefore(start)) &&
        (end == null || !end.isBefore(day));
  }

  @override
  bool operator ==(Object other) => other is Partner && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// All slots: the partners, and where a free slot invites businesses.
@immutable
class PartnerBoard {
  const new({required this.partners, required this.vacancySlots, this.contact});

  static const empty = PartnerBoard(partners: [], vacancySlots: {});

  final List<Partner> partners;
  final Set<PartnerSlot> vacancySlots;
  final Uri? contact;

  /// Who stands in [slot] on [day] for someone in [ortsteil]: a partner of
  /// that Ortsteil first, then one for everyone; the same partner stays all
  /// day so the page does not jump. Null when the slot is free.
  Partner? at(PartnerSlot slot, CalendarDate day, String? ortsteil) {
    final running = [
      for (final p in partners)
        if (p.slots.contains(slot) && p.isRunningOn(day)) p,
    ];
    final local = [
      for (final p in running)
        if (ortsteil != null && p.ortsteile.contains(ortsteil)) p,
    ];
    final general = [
      for (final p in running)
        if (p.ortsteile.isEmpty) p,
    ];
    final pool = local.isNotEmpty ? local : general;
    if (pool.isEmpty) return null;
    return pool[(day.year * 400 + day.month * 31 + day.day) % pool.length];
  }
}

/// Reads the backend's answer; null when it is not one.
PartnerBoard? parsePartnerBoard(Object? json) {
  if (json is! Map<String, Object?>) return null;
  Set<PartnerSlot> slots(Object? v) => {
    if (v is List<Object?>)
      for (final name in v.whereType<String>())
        ?PartnerSlot.values.where((s) => s.name == name).firstOrNull,
  };
  final list = json['partners'];
  return PartnerBoard(
    contact: switch (json['contact']) {
      final String c => Uri.tryParse(c),
      _ => null,
    },
    vacancySlots: slots(json['vacancySlots']),
    partners: List.unmodifiable([
      if (list is List<Object?>)
        for (final p in list.whereType<Map<String, Object?>>())
          if ((p['id'], p['name'], p['text'], p['url']) case (
            final String id,
            final String name,
            final String text,
            final String url,
          ))
            Partner(
              id: id,
              name: name,
              text: text,
              textEn: switch (p['textEn']) {
                final String t => t,
                _ => null,
              },
              url: Uri.parse(url),
              slots: slots(p['slots']),
              ortsteile: switch (p['ortsteile']) {
                final List<Object?> ids => List.unmodifiable(
                  ids.whereType<String>(),
                ),
                _ => const [],
              },
              from: CalendarDate.tryParse(p['from']),
              until: CalendarDate.tryParse(p['until']),
            ),
    ]),
  );
}

abstract interface class PartnerRepository {
  Future<Result<PartnerBoard, FetchFailure>> board();
}

final class ApiPartnerRepository implements PartnerRepository {
  new(this._client);

  final http.Client _client;

  @override
  Future<Result<PartnerBoard, FetchFailure>> board() async =>
      switch (await fetchJson(_client, kalkarApi('/partners.json'))) {
        Ok(:final value) => switch (parsePartnerBoard(value)) {
          final PartnerBoard board => Ok(board),
          null => const Err(FormatFailure()),
        },
        Err(:final failure) => Err(failure),
      };
}

/// Whether the slots "Partner vor Ort" show at all. Off until further
/// notice (the user's decision of 27.10.2026); the backend keeps serving
/// `/partners.json`, so turning them on is this one line.
final partnersEnabledProvider = Provider<bool>((ref) => false);

final partnerRepositoryProvider = Provider<PartnerRepository>(
  (ref) => ApiPartnerRepository(ref.watch(httpClientProvider)),
);

/// The slots; empty (nothing shown) when the backend does not answer.
final partnerBoardProvider = FutureProvider<PartnerBoard>((ref) async {
  final result = await ref.watch(partnerRepositoryProvider).board();
  return switch (result) {
    Ok(:final value) => value,
    Err() => PartnerBoard.empty,
  };
});

/// What stands in [PartnerSlot] today for the chosen Ortsteil.
final ProviderFamily<Partner?, PartnerSlot> partnerInSlotProvider =
    Provider.family<Partner?, PartnerSlot>((ref, slot) {
      final board = ref.watch(partnerBoardProvider).value ?? PartnerBoard.empty;
      final today = CalendarDate.of(ref.watch(clockProvider).now());
      return board.at(slot, today, ref.watch(selectedOrtsteilProvider).value);
    });

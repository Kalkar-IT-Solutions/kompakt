import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/features/events/events_providers.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/waste/waste_calendar.dart';
import 'package:kalkar_kompakt/features/waste/waste_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How a saved event is recognised again: title and start, since the
/// sources give no stable ids.
String savedEventKey(TownEvent event) =>
    '${event.title}|${event.start.toIso8601String()}';

/// The events the user keeps in their own calendar; on the device only.
abstract interface class SavedEventsRepository {
  Future<Set<String>> load();

  Future<void> save(Set<String> keys);
}

final class PrefsSavedEventsRepository implements SavedEventsRepository {
  new(this._prefs);

  static const _key = 'events.saved';

  final SharedPreferencesAsync _prefs;

  @override
  Future<Set<String>> load() async =>
      (await _prefs.getStringList(_key) ?? const []).toSet();

  @override
  Future<void> save(Set<String> keys) =>
      _prefs.setStringList(_key, keys.toList()..sort());
}

/// Keeps them in memory; for tests and goldens.
final class InMemorySavedEventsRepository implements SavedEventsRepository {
  new([Set<String>? stored]) : stored = stored ?? <String>{};

  Set<String> stored;

  @override
  Future<Set<String>> load() async => stored;

  @override
  Future<void> save(Set<String> keys) async => stored = keys;
}

final savedEventsRepositoryProvider = Provider<SavedEventsRepository>(
  (ref) => PrefsSavedEventsRepository(SharedPreferencesAsync()),
);

/// The keys of the saved events. Saves first, then shows.
class SavedEventsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() => ref.read(savedEventsRepositoryProvider).load();

  /// Puts [event] into the calendar, or takes it out again.
  Future<void> toggle(TownEvent event) async {
    final current = state.value ?? await future;
    final key = savedEventKey(event);
    final next = current.contains(key)
        ? ({...current}..remove(key))
        : {...current, key};
    await ref.read(savedEventsRepositoryProvider).save(next);
    if (ref.mounted) state = AsyncData(Set.unmodifiable(next));
  }
}

final savedEventsProvider =
    AsyncNotifierProvider<SavedEventsNotifier, Set<String>>(
      SavedEventsNotifier.new,
    );

/// One line of the user's own calendar.
@immutable
sealed class AgendaEntry {
  const new();

  CalendarDate get day;

  /// Within a day: pickups first (the bins go out in the morning), then
  /// events by time.
  DateTime get sortKey;
}

final class EventEntry extends AgendaEntry {
  const new(this.event);

  final TownEvent event;

  @override
  CalendarDate get day => event.day;

  @override
  DateTime get sortKey => event.start;
}

final class PickupEntry extends AgendaEntry {
  const new(this.pickup);

  final WastePickup pickup;

  @override
  CalendarDate get day => pickup.date;

  @override
  DateTime get sortKey => pickup.date.atLocal();
}

/// The user's calendar: the events they saved and the pickups of their
/// district, by day. Pure.
List<AgendaEntry> buildAgenda({
  required List<TownEvent> events,
  required Set<String> saved,
  required List<WastePickup> pickups,
}) => [
  for (final e in events)
    if (saved.contains(savedEventKey(e))) EventEntry(e),
  for (final p in pickups) PickupEntry(p),
]..sort((a, b) => a.sortKey.compareTo(b.sortKey));

final myCalendarProvider = FutureProvider<List<AgendaEntry>>((ref) async {
  final events = await ref.watch(upcomingEventsProvider.future);
  final saved = await ref.watch(savedEventsProvider.future);
  final pickups = await ref.watch(upcomingPickupsProvider.future);
  return buildAgenda(events: events, saved: saved, pickups: pickups);
});

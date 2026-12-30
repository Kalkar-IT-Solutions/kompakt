import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/community/community.dart';
import 'package:kalkar_kompakt/features/events/events_repository.dart';
import 'package:kalkar_kompakt/features/events/town_event.dart';
import 'package:kalkar_kompakt/features/local/local_repository.dart';

/// Which dates the events page shows: all, those of the chosen Ortsteil,
/// the council's, or the user's own calendar.
enum EventFilter { all, ortsteil, council, mine }

class EventFilterNotifier extends Notifier<EventFilter> {
  @override
  EventFilter build() => EventFilter.all;

  // A method, not a setter: it is the intent the view calls.
  // ignore: use_setters_to_change_properties
  void select(EventFilter filter) => state = filter;
}

final eventFilterProvider = NotifierProvider<EventFilterNotifier, EventFilter>(
  EventFilterNotifier.new,
);

/// Dates still ahead, earliest first; an `AsyncError` with a
/// `FetchFailure` when the seed cannot be read. Confirmed reports of users
/// join in unless a source has the same date; a date confirmed as called
/// off drops out.
final upcomingEventsProvider = FutureProvider<List<TownEvent>>((ref) async {
  final result = await ref.watch(eventsRepositoryProvider).all();
  final community = await ref.watch(communityProvider.future);
  final now = ref.watch(clockProvider).now();
  bool isShown(TownEvent e) =>
      e.isUpcomingAt(now) &&
      !community.isInactive(CorrectionType.event, eventKey(e));
  return switch (result) {
    Ok(:final value) => [
      ...value,
      for (final r in community.events)
        if (!value.any((e) => isSameEvent(e, r))) r,
    ].where(isShown).toList()..sort((a, b) => a.start.compareTo(b.start)),
    Err(:final failure) => throw failure,
  };
});

/// The upcoming dates after the filter; the own calendar has its own
/// provider (it also holds the pickups).
final filteredEventsProvider = Provider<AsyncValue<List<TownEvent>>>((ref) {
  final filter = ref.watch(eventFilterProvider);
  final ortsteil = ref.watch(selectedOrtsteilProvider).value;
  return ref
      .watch(upcomingEventsProvider)
      .whenData(
        (events) => switch (filter) {
          EventFilter.all || EventFilter.mine => events,
          // Without a chosen Ortsteil the view falls back to all.
          EventFilter.ortsteil when ortsteil == null => events,
          EventFilter.ortsteil =>
            events.where((e) => e.ortsteile.contains(ortsteil)).toList(),
          EventFilter.council =>
            events.where((e) => e.kind == EventKind.council).toList(),
        },
      );
});

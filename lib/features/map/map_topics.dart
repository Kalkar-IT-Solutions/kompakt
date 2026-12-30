import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/features/map/map_points.dart';

/// What the map shows. One topic at a time: with every kind as a filter
/// of its own the chips covered the map and the pins each other.
enum MapTopic {
  /// Little enough to read at once: where to buy local food, the museums
  /// and what is closed.
  overview(HorizontSymbols.map, {
    MapPointKind.farm,
    MapPointKind.market,
    MapPointKind.museum,
    MapPointKind.closure,
  }),
  shopping(HorizontSymbols.shoppingCart, {
    MapPointKind.shop,
    MapPointKind.farm,
    MapPointKind.market,
  }),
  food(HorizontSymbols.restaurant, {MapPointKind.food}),

  /// Shown by the stop sign itself, not by a symbol.
  bus(null, {MapPointKind.stop}),
  trips(HorizontSymbols.fort, {
    MapPointKind.sight,
    MapPointKind.museum,
    MapPointKind.church,
    MapPointKind.leisure,
  }),
  events(HorizontSymbols.calendarToday, {MapPointKind.event}),
  roads(HorizontSymbols.construction, {MapPointKind.closure}),
  family(HorizontSymbols.childCare, {MapPointKind.kids, MapPointKind.sport}),
  health(HorizontSymbols.healthAndSafety, {MapPointKind.health}),
  everyday(HorizontSymbols.locationCity, {MapPointKind.everyday}),
  stay(HorizontSymbols.hotel, {MapPointKind.stay});

  new(this.symbol, this.kinds);

  /// The topic a link names: `/karte?thema=ausfluege`.
  static MapTopic? fromLink(Uri uri) => switch (uri.queryParameters['thema']) {
    'einkaufen' => shopping,
    'essen' => food,
    'bus' => bus,
    'ausfluege' => trips,
    'termine' => events,
    'sperrungen' => roads,
    'familie' => family,
    'gesundheit' => health,
    'alltag' => everyday,
    'uebernachten' => stay,
    _ => null,
  };

  final IconData? symbol;
  final Set<MapPointKind> kinds;

  /// The topics with a chip on the map; the others stand in the sheet.
  static const List<MapTopic> quick = [shopping, food, bus, trips];
}

/// The topic on the map, for the visit only.
class MapTopicNotifier extends Notifier<MapTopic> {
  @override
  MapTopic build() => MapTopic.overview;

  // ignore: use_setters_to_change_properties, reads as an action
  void show(MapTopic topic) => state = topic;
}

final mapTopicProvider = NotifierProvider<MapTopicNotifier, MapTopic>(
  MapTopicNotifier.new,
);

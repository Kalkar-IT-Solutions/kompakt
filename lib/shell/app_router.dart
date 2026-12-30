import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kalkar_kompakt/features/community/report_screen.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/farm_shops/farm_shops_screen.dart';
import 'package:kalkar_kompakt/features/food/food_screen.dart';
import 'package:kalkar_kompakt/features/home/home_screen.dart';
import 'package:kalkar_kompakt/features/info/info_screen.dart';
import 'package:kalkar_kompakt/features/local/vereine_screen.dart';
import 'package:kalkar_kompakt/features/map/map_screen.dart';
import 'package:kalkar_kompakt/features/map/map_topics.dart';
import 'package:kalkar_kompakt/features/more/more_screen.dart';
import 'package:kalkar_kompakt/features/more/settings_screen.dart';
import 'package:kalkar_kompakt/features/roads/roads_screen.dart';
import 'package:kalkar_kompakt/features/sources/sources_screen.dart';
import 'package:kalkar_kompakt/features/support/support_screen.dart';
import 'package:kalkar_kompakt/features/today/today_screen.dart';
import 'package:kalkar_kompakt/features/waste/waste_screen.dart';
import 'package:kalkar_kompakt/shell/app_shell.dart';
import 'package:kalkar_kompakt/shell/areas.dart';

/// The addresses of the app. On the web each has one (`#/abfall`), so the
/// browser's back button and shared links work; the landing page links to
/// some of them.
abstract final class AppRoutes {
  static const home = '/';
  static const weather = '/wetter';
  static const waste = '/abfall';
  static const events = '/termine';
  static const info = '/info';
  static const vereine = '/vereine';
  static const shopping = '/einkaufen';
  static const food = '/essen';
  static const map = '/karte';
  static const roads = '/strassen';
  static const report = '/mitmachen';
  static const settings = '/einstellungen';
  static const more = '/mehr';

  /// Pages behind the settings, not areas of their own.
  static const sources = '/quellen';
  static const support = '/unterstuetzen';
}

Widget _screen(AppArea area) => switch (area) {
  AppArea.home => const HomeScreen(),
  AppArea.weather => const TodayScreen(),
  AppArea.waste => const WasteScreen(),
  AppArea.events => const EventsScreen(),
  AppArea.map => const MapScreen(),
  AppArea.roads => const RoadsScreen(),
  AppArea.shopping => const FarmShopsScreen(),
  AppArea.food => const FoodScreen(),
  AppArea.vereine => const VereineScreen(),
  AppArea.info => const InfoScreen(),
  AppArea.report => const ReportScreen(),
  AppArea.settings => const SettingsScreen(),
};

/// The areas without a tab as pages on top of a tab's first page. Beside
/// the rail they replace each other without a slide, like tabs.
List<RouteBase> _pages() => [
  for (final area in AppArea.withoutTab)
    GoRoute(
      path: area.route.substring(1),
      pageBuilder: (context, state) =>
          platformPage(context, state, _screen(area)),
    ),
  for (final (route, page) in const [
    (AppRoutes.sources, SourcesScreen()),
    (AppRoutes.support, SupportScreen()),
  ])
    GoRoute(
      path: route.substring(1),
      pageBuilder: (context, state) => platformPage(context, state, page),
    ),
];

/// A link may name the topic of the map; the address then drops it, since
/// the choice changes on the map.
GoRouterRedirect _openTopic(Ref ref) => (_, state) {
  final topic = MapTopic.fromLink(state.uri);
  if (topic == null) return null;
  scheduleMicrotask(() => ref.read(mapTopicProvider.notifier).show(topic));
  return AppRoutes.map;
};

/// Five tabs that keep their place: start, events, waste, map, more. The
/// other areas open inside the start tab (from a tile, a link or the rail)
/// or inside "Mehr".
final appRouterProvider = Provider<GoRouter>((ref) {
  GoRouter.optionURLReflectsImperativeAPIs = true;
  final router = GoRouter(
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          for (final tab in AppArea.tabs)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: tab.route,
                  redirect: tab == AppArea.map ? _openTopic(ref) : null,
                  builder: (_, _) => _screen(tab),
                  routes: tab == AppArea.home ? _pages() : const [],
                ),
              ],
            ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.more,
                builder: (_, _) => const MoreScreen(),
                routes: _pages(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

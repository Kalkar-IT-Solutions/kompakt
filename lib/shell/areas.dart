import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/window_size.dart';

/// An area of the app: where it lives, its name and its sign.
enum AppArea {
  home(AppRoutes.home, HorizontSymbols.home),
  weather(AppRoutes.weather, HorizontSymbols.wbSunny),
  waste(AppRoutes.waste, HorizontSymbols.delete),
  events(AppRoutes.events, HorizontSymbols.calendarToday),
  map(AppRoutes.map, HorizontSymbols.map),
  roads(AppRoutes.roads, HorizontSymbols.construction),
  shopping(AppRoutes.shopping, HorizontSymbols.shoppingCart),
  food(AppRoutes.food, HorizontSymbols.restaurant),
  vereine(AppRoutes.vereine, HorizontSymbols.groups),
  info(AppRoutes.info, HorizontSymbols.info),
  report(AppRoutes.report, HorizontSymbols.editNote),
  settings(AppRoutes.settings, HorizontSymbols.settings);

  new(this.route, this.symbol);

  final String route;
  final IconData symbol;

  /// The areas with a tab of their own on a phone, in the order of the
  /// tabs; all others stand under "Mehr".
  static const List<AppArea> tabs = [home, events, waste, map];

  static List<AppArea> get withoutTab => [
    for (final a in values)
      if (!tabs.contains(a)) a,
  ];

  String label(AppLocalizations l10n) => switch (this) {
    home => l10n.navHome,
    weather => l10n.navWeather,
    waste => l10n.navWaste,
    events => l10n.navEvents,
    map => l10n.mapTitle,
    roads => l10n.roadsTitle,
    shopping => l10n.shoppingTitle,
    food => l10n.foodTitle,
    vereine => l10n.vereineTitle,
    info => l10n.navInfo,
    report => l10n.reportTitle,
    settings => l10n.settingsTitle,
  };

  /// The area shown at [location], whichever tab leads there.
  static AppArea? at(String location) {
    final path = location.startsWith('${AppRoutes.more}/')
        ? location.substring(AppRoutes.more.length)
        : location;
    if (path == AppRoutes.sources || path == AppRoutes.support) return settings;
    return values.where((a) => a.route == path).firstOrNull;
  }
}

/// Where the user is, pushed pages included.
String currentLocation(BuildContext context) =>
    GoRouter.of(context)
        .routerDelegate
        .currentConfiguration
        .last
        .matchedLocation;

/// Whether the window shows the rail or sidebar with every area instead of
/// the tabs at the bottom.
bool hasSideNavigation(BuildContext context) =>
    WindowSize.forWidth(MediaQuery.sizeOf(context).width) != WindowSize.compact;

/// Opens an area from inside a page. An area with a tab switches to it;
/// any other opens on top of the page, so the way back leads here.
void openArea(BuildContext context, String route) {
  final here = currentLocation(context);
  final hasTab = AppArea.tabs.any((a) => a.route == route);
  final isUnderMore = here.startsWith(AppRoutes.more);
  final isInHomeTab = !AppArea.tabs.skip(1).any((a) => a.route == here);
  if (hasTab || !isInHomeTab) {
    context.go(route);
  } else if (here == AppRoutes.home) {
    context.go(route);
  } else if (here == AppRoutes.more) {
    context.go('${AppRoutes.more}$route');
  } else {
    unawaited(context.push(isUnderMore ? '${AppRoutes.more}$route' : route));
  }
}

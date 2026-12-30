import 'dart:math' as math;
import 'dart:ui' show ImageFilter, SemanticsRole;

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/areas.dart';
import 'package:kalkar_kompakt/shell/window_size.dart';
import 'package:kalkar_kompakt/theme/surface.dart';
import 'package:material_ui/material_ui.dart';

/// A page with the platform's own transition: the swipe back on iOS, the
/// predictive back on Android.
Page<void> platformPage(
  BuildContext context,
  GoRouterState state,
  Widget child,
) => _AreaPage(
  key: state.pageKey,
  name: state.uri.path,
  slides: !hasSideNavigation(context),
  child: child,
);

/// One kind of page for every width: with two, turning the phone would
/// replace the open page and lose its place.
class _AreaPage extends MaterialPage<void> {
  const new({
    required super.child,
    required this.slides,
    super.key,
    super.name,
  });

  final bool slides;

  @override
  Route<void> createRoute(BuildContext context) => _AreaRoute(this);
}

class _AreaRoute extends PageRoute<void> with MaterialRouteTransitionMixin {
  new(_AreaPage page) : super(settings: page);

  _AreaPage get _page => settings as _AreaPage;

  @override
  Widget buildContent(BuildContext context) => _page.child;

  @override
  bool get maintainState => _page.maintainState;

  @override
  Duration get transitionDuration =>
      _page.slides ? super.transitionDuration : Duration.zero;

  @override
  Duration get reverseTransitionDuration =>
      _page.slides ? super.reverseTransitionDuration : Duration.zero;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _page.slides
      ? super.buildTransitions(context, animation, secondaryAnimation, child)
      : child;
}

/// The frame of the app. A phone has five tabs in a capsule that floats at
/// the bottom; from 600 a rail and from 1200 a sidebar show every
/// area.
class AppShell extends StatelessWidget {
  const new({required this.shell, super.key});

  final StatefulNavigationShell shell;

  /// A tap on the tab in use leads back to its first page.
  void _select(int index) =>
      shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.forWidth(MediaQuery.sizeOf(context).width);
    if (size == WindowSize.compact) {
      return Scaffold(
        extendBody: true,
        body: shell,
        bottomNavigationBar: FloatingTabs(
          index: shell.currentIndex,
          onSelect: _select,
        ),
      );
    }
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SideNavigation(isWide: size == WindowSize.large),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              child: shell,
            ),
          ),
        ],
      ),
    );
  }
}

/// The tabs of a phone: a capsule that floats above the page, as in
/// Tourenfuchs and Morgenausgabe. The page runs on below it; the Scaffold
/// hands its height on as bottom padding, so every page can scroll clear.
class FloatingTabs extends StatelessWidget {
  const new({required this.index, required this.onSelect, super.key});

  /// Wider than this the five tabs would drift apart.
  static const double _maxWidth = 440;

  final int index;
  final ValueChanged<int> onSelect;

  /// Signs, words and the bar grow with the text size of the device, as far
  /// as five words still stand side by side.
  static double _growth(BuildContext context) =>
      (MediaQuery.textScalerOf(context).scale(10) / 10).clamp(1, 1.35);

  /// The home indicator may lie close below the capsule, the buttons of
  /// Android need their full room.
  static double _bottom(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return Theme.of(context).platform == TargetPlatform.iOS && !kIsWeb
        ? math.max(HzSpace.s12, inset - HzSpace.s12)
        : inset + HzSpace.s12;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = HorizontTheme.of(context).colors;
    final grow = _growth(context);
    final isOpaque = MediaQuery.highContrastOf(context);
    final tabs = [
      for (final a in AppArea.tabs) (a.symbol, a.label(l10n)),
      (HorizontSymbols.moreHoriz, l10n.navMore),
    ];
    final bar = Padding(
      padding: EdgeInsets.fromLTRB(
        HzSpace.s16,
        HzSpace.s8,
        HzSpace.s16,
        _bottom(context),
      ),
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: DecoratedBox(
            decoration: const ShapeDecoration(
              shape: LiftedBorder(borderRadius: Radii.capsule),
            ),
            child: ClipRRect(
              borderRadius: Radii.capsule,
              child: BackdropFilter(
                enabled: !isOpaque,
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Material(
                  color: c.surface.withValues(alpha: isOpaque ? 1 : 0.86),
                  shape: RoundedRectangleBorder(
                    borderRadius: Radii.capsule,
                    side: surfaceEdge(
                      c,
                      Theme.of(context).brightness,
                      highContrast: isOpaque,
                    ),
                  ),
                  child: MediaQuery.withNoTextScaling(
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      role: SemanticsRole.tabBar,
                      child: Padding(
                        padding: const EdgeInsets.all(HzSpace.s4),
                        child: Row(
                          children: [
                            for (final (i, (symbol, label)) in tabs.indexed)
                              Expanded(
                                child: _Tab(
                                  symbol: symbol,
                                  label: label,
                                  grow: grow,
                                  isHere: i == index,
                                  onTap: () => onSelect(i),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (tabs[index].$1 == AppArea.map.symbol) return bar;
    // The page fades out below the capsule instead of peeping out in slices;
    // the map stays clear.
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [c.bg.withValues(alpha: 0), c.bg],
                  stops: const [0, 0.85],
                ),
              ),
            ),
          ),
        ),
        bar,
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const new({
    required this.symbol,
    required this.label,
    required this.grow,
    required this.isHere,
    required this.onTap,
  });

  final IconData symbol;
  final String label;
  final double grow;
  final bool isHere;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = HorizontTheme.of(context).colors;
    final ink = isHere ? c.accentText : c.textMuted;
    return MergeSemantics(
      child: Semantics(
        role: SemanticsRole.tab,
        selected: isHere,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Ink(
            height: 54 * grow,
            decoration: ShapeDecoration(
              color: isHere ? c.accentTint : null,
              shape: const StadiumBorder(),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ExcludeSemantics(
                  child: Icon(symbol, size: HzIconSize.tab * grow, color: ink),
                ),
                const SizedBox(height: HzSpace.s2),
                Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: horizontTextStyle(
                    HzType.callout,
                    ink,
                  ).copyWith(fontSize: 11 * grow, height: 1.2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Every area beside the page: a narrow rail with the word below the sign,
/// or, with room, a sidebar with both in a line. Settings stand apart at
/// the foot.
class _SideNavigation extends StatelessWidget {
  const new({required this.isWide});

  static const double _railWidth = 96;

  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = HorizontTheme.of(context).colors;
    final here = AppArea.at(currentLocation(context));
    Widget item(AppArea area) =>
        _SideItem(area: area, isHere: area == here, isWide: isWide);
    return Material(
      color: c.sunken,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: BorderDirectional(end: BorderSide(color: c.line)),
        ),
        child: SafeArea(
          right: false,
          child: SizedBox(
            width: isWide ? HzSize.sidebar : _railWidth,
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              label: l10n.navAreas,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: isWide ? 1.6 : 1.2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(HzSpace.s8),
                        children: [
                          _Brand(isWide: isWide),
                          for (final a in AppArea.values)
                            if (a != AppArea.settings) item(a),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(HzSpace.s8),
                      child: item(AppArea.settings),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const new({required this.isWide});

  final bool isWide;

  @override
  Widget build(BuildContext context) {
    const mark = ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.all(Radius.circular(HzSoft.control)),
        child: Image(
          image: AssetImage('assets/brand/icon.png'),
          width: 36,
          height: 36,
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        HzSpace.s8,
        HzSpace.s8,
        HzSpace.s8,
        HzSpace.s16,
      ),
      child: isWide
          ? Row(
              children: [
                mark,
                const SizedBox(width: HzSpace.s12),
                Expanded(
                  child: Text(
                    AppLocalizations.of(context).appTitle,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            )
          : const Center(child: mark),
    );
  }
}

class _SideItem extends StatelessWidget {
  const new({required this.area, required this.isHere, required this.isWide});

  final AppArea area;
  final bool isHere;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final c = HorizontTheme.of(context).colors;
    final ink = isHere ? c.accentText : c.textMuted;
    final label = area.label(AppLocalizations.of(context));
    const radius = BorderRadius.all(Radius.circular(HzSoft.tile));
    final sign = Icon(area.symbol, size: HzIconSize.tab, color: ink);
    return Semantics(
      button: true,
      selected: isHere,
      child: InkWell(
        borderRadius: radius,
        onTap: () => context.go(area.route),
        child: isWide
            ? Container(
                constraints: const BoxConstraints(minHeight: HzSize.row),
                padding: const EdgeInsets.symmetric(horizontal: HzSpace.s12),
                decoration: BoxDecoration(
                  color: isHere ? c.accentTint : null,
                  borderRadius: radius,
                ),
                child: Row(
                  children: [
                    ExcludeSemantics(child: sign),
                    const SizedBox(width: HzSpace.s12),
                    Expanded(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(color: isHere ? c.accentText : c.text),
                      ),
                    ),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(vertical: HzSpace.s4),
                child: Column(
                  children: [
                    Container(
                      width: 56,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isHere ? c.accentTint : null,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(HzSoft.box),
                        ),
                      ),
                      child: ExcludeSemantics(child: sign),
                    ),
                    const SizedBox(height: HzSpace.s2),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: horizontTextStyle(
                        HzType.callout,
                        ink,
                      ).copyWith(fontSize: 12, height: 1.2),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

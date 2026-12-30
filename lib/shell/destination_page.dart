import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:kalkar_kompakt/shell/app_router.dart';
import 'package:kalkar_kompakt/shell/areas.dart';
import 'package:kalkar_kompakt/shell/town_hall_silhouette.dart';
import 'package:kalkar_kompakt/shell/window_size.dart';
import 'package:kalkar_kompakt/theme/app_symbols.dart';
import 'package:material_ui/material_ui.dart';

/// A page of the app: a Kennung over the title, then [slivers]. Once the
/// title has scrolled away a slim bar keeps it in sight. A page opened on
/// top of another leads with a way back, unless the rail shows every area
/// anyway. Content is capped at a readable width and gets the gutter of
/// the window size.
class DestinationPage extends StatefulWidget {
  const new({
    required this.kennung,
    required this.title,
    required this.slivers,
    this.onRefresh,
    this.isHome = false,
    this.belowTitle,
    super.key,
  });

  /// A quiet control under the title (the Ortsteil on the start page).
  final Widget? belowTitle;

  /// The start page shows the town hall at its foot.
  final bool isHome;

  final String kennung;
  final String title;
  final List<Widget> slivers;

  /// Pull to refresh, when the page has live data; with a mouse there is a
  /// button for it.
  final RefreshCallback? onRefresh;

  /// Rows wider than this are hard to follow from the name to the value.
  static const double maxContentWidth = 960;

  @override
  State<DestinationPage> createState() => _DestinationPageState();
}

class _DestinationPageState extends State<DestinationPage> {
  bool _isTitleGone = false;

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final gone = n.metrics.pixels > _barThreshold;
    if (gone != _isTitleGone) setState(() => _isTitleGone = gone);
    return false;
  }

  double get _barThreshold => MediaQuery.textScalerOf(context).scale(48);

  @override
  Widget build(BuildContext context) {
    final hasBack = !hasSideNavigation(context) && Navigator.canPop(context);
    final onRefresh = widget.onRefresh;
    final hasButton =
        onRefresh != null && (kIsWeb || hasSideNavigation(context));
    final scroll = LayoutBuilder(
      builder: (context, constraints) {
        final gutter = WindowSize.forWidth(constraints.maxWidth).gutter;
        final spare =
            constraints.maxWidth - DestinationPage.maxContentWidth - 2 * gutter;
        final side = spare > 0 ? gutter + spare / 2 : gutter;
        return CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsetsDirectional.fromSTEB(
                side,
                hasBack ? HzSpace.s4 : HzSpace.s16,
                side,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasBack) const BackToStart(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: HorizontTitle(
                            kennung: widget.kennung,
                            title: widget.title,
                            below: widget.belowTitle,
                          ),
                        ),
                        if (hasButton)
                          IconButton(
                            tooltip: AppLocalizations.of(context).refresh,
                            icon: const Icon(AppSymbols.refresh),
                            onPressed: onRefresh,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            for (final sliver in widget.slivers)
              SliverPadding(
                padding: EdgeInsetsDirectional.symmetric(horizontal: side),
                sliver: sliver,
              ),
            SliverPadding(
              padding: EdgeInsets.only(
                bottom: HzSpace.s32 + MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ],
        );
      },
    );
    final body = onRefresh == null
        ? scroll
        : RefreshIndicator.adaptive(onRefresh: onRefresh, child: scroll);
    return Scaffold(
      body: Stack(
        children: [
          // The town hall stands at the foot of the window, on the right,
          // the page scrolling over it.
          if (widget.isHome)
            const PositionedDirectional(end: 0, bottom: 0, child: _Backdrop()),
          NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: SafeArea(bottom: false, child: body),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _SlimBar(
              title: widget.title,
              isShown: _isTitleGone,
              hasBack: hasBack,
            ),
          ),
        ],
      ),
    );
  }
}

/// The title in one line on see-through ground, once the large one is out
/// of sight. Hidden from screen readers: the page already has its title.
class _SlimBar extends StatelessWidget {
  const new({
    required this.title,
    required this.isShown,
    required this.hasBack,
  });

  final String title;
  final bool isShown;
  final bool hasBack;

  @override
  Widget build(BuildContext context) {
    final c = HorizontTheme.of(context).colors;
    return IgnorePointer(
      ignoring: !isShown,
      child: ExcludeSemantics(
        excluding: !isShown,
        child: AnimatedOpacity(
          opacity: isShown ? 1 : 0,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : HzMotion.fast,
          child: ClipRect(
            child: BackdropFilter(
              enabled: isShown,
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: c.bg.withValues(alpha: 0.88),
                  border: Border(bottom: BorderSide(color: c.line)),
                ),
                child: SafeArea(
                  bottom: false,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.4,
                    child: SizedBox(
                      height: HzSize.touch,
                      child: NavigationToolbar(
                        leading: hasBack
                            ? const Padding(
                                padding: EdgeInsetsDirectional.only(
                                  start: HzSpace.s8,
                                ),
                                child: BackToStart(isIconOnly: true),
                              )
                            : null,
                        middle: ExcludeSemantics(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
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
      ),
    );
  }
}

/// The silhouette, its edge a little inside the window.
class _Backdrop extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // Half the window high, but at most 420 and 70 % of the width wide.
    final maxWidth = (size.width * 0.7).clamp(0.0, 420.0);
    final height = (size.height * 0.5).clamp(0.0, maxWidth * 66.7 / 64);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: HzSpace.s16),
      child: SizedBox(height: height, child: const TownHallSilhouette()),
    );
  }
}

/// Back to where the page was opened from, or, on a page opened from a
/// link, to the start.
class BackToStart extends StatelessWidget {
  const new({this.isIconOnly = false, super.key});

  final bool isIconOnly;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void back() =>
        context.canPop() ? context.pop() : context.go(AppRoutes.home);
    final icon = Icon(horizontBackSymbol(Theme.of(context).platform));
    if (isIconOnly) {
      return IconButton(tooltip: l10n.backToStart, icon: icon, onPressed: back);
    }
    return Transform.translate(
      // The sign lines up with the text below it.
      offset: Offset(
        Directionality.of(context) == TextDirection.ltr
            ? -HzSpace.s8
            : HzSpace.s8,
        0,
      ),
      child: TextButton.icon(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: HzSpace.s8),
        ),
        onPressed: back,
        icon: icon,
        label: Text(l10n.backToStart),
      ),
    );
  }
}

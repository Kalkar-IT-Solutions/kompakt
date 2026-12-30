import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:horizont/horizont.dart';
import 'package:kalkar_kompakt/features/events/events_screen.dart';
import 'package:kalkar_kompakt/features/map/map_points.dart';
import 'package:kalkar_kompakt/features/map/map_screen.dart';
import 'package:kalkar_kompakt/features/map/map_style.dart';
import 'package:kalkar_kompakt/features/roads/road_works.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';
import 'package:maplibre/maplibre.dart'
    show
        CameraAnimation,
        CameraUpdate,
        Expression,
        Feature,
        GeoBox,
        Geographic,
        LineString,
        MapController,
        MapEventCameraMove,
        MapLibreMap,
        MapOptions,
        MapStyle,
        Marker,
        PolylineLayer,
        WidgetLayer;
import 'package:material_ui/material_ui.dart';

/// Draws [points] and calls back when one is tapped.
typedef MapCanvas = Widget Function(
  List<MapPoint> points,
  void Function(MapPoint) onTap,
);

/// The MapLibre map with the self-hosted tiles; tests put a plain list in
/// its place (a platform view does not run in widget tests).
final mapCanvasProvider = Provider<MapCanvas>(
  (ref) =>
      (points, onTap) => _KalkarMap(points: points, onTap: onTap),
);

/// A closure, not works with limits only.
bool _isClosed(MapPoint p) => switch (p.items.firstOrNull) {
  final RoadWork w => w.isClosure,
  _ => true,
};

class _KalkarMap extends ConsumerStatefulWidget {
  const new({required this.points, required this.onTap});

  final List<MapPoint> points;
  final void Function(MapPoint) onTap;

  @override
  ConsumerState<_KalkarMap> createState() => _KalkarMapState();
}

/// Follows the zoom to bundle pins (see [clusterStep]); rebuilds only when
/// the step changes.
class _KalkarMapState extends ConsumerState<_KalkarMap> {
  static const double _pin = 36;

  MapController? _controller;
  double? _step;
  bool _stepKnown = false;
  double _zoom = 13;

  void _onCameraMove(MapEventCameraMove event) {
    _zoom = event.camera.zoom;
    final step = clusterStep(_zoom);
    if (step != _step) setState(() => _step = step);
  }

  /// Closer in on a bundle, so its pins come apart.
  void _open(MapCluster c) {
    if (c.count == 1) {
      widget.onTap(c.first);
    } else {
      final controller = _controller;
      if (controller == null) return;
      unawaited(
        controller.animateCamera(
          CameraUpdate.position(
            center: Geographic(lon: c.lon, lat: c.lat),
            zoom: (_zoom + 2).clamp(11.5, 16),
          ),
          animation: const CameraAnimation.ease(duration: HzMotion.calm),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final l10n = AppLocalizations.of(context);
    final theme = HorizontTheme.of(context);
    final start = ref.watch(mapStartProvider);
    if (!_stepKnown) {
      _step = clusterStep(start.zoom);
      _stepKnown = true;
    }
    final clusters = clusterPoints(points, _step);
    final style = kalkarMapStyle(
      theme.colors,
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    return Stack(
      children: [
        MapLibreMap(
          // A new style (light or dark) or another Ortsteil needs a new
          // map: the options are read once.
          key: ValueKey((style.hashCode, start)),
          onMapCreated: (controller) => _controller = controller,
          onCameraMove: _onCameraMove,
          options: MapOptions(
            style: MapStyle.json(style),
            initCamera: CameraUpdate.position(
              center: Geographic(lon: start.lon, lat: start.lat),
              zoom: start.zoom,
            ),
            minZoom: 9,
            maxZoom: 18,
            maxBounds: const GeoBox(
              west: 6.10,
              south: 51.62,
              east: 6.52,
              north: 51.86,
            ),
          ),
          layers: [
            // Stretches of road under the pins: closed ones red, works
            // with limits orange; see-through, so street names stay
            // readable.
            for (final (closed, color) in [
              (false, theme.colors.warning),
              (true, theme.colors.critical),
            ])
              PolylineLayer(
                polylines: [
                  for (final p in points)
                    if (p.line.length > 1 && _isClosed(p) == closed)
                      Feature(
                        geometry: LineString.from([
                          for (final c in p.line)
                            Geographic(lon: c.lon, lat: c.lat),
                        ]),
                      ),
                ],
                color: Expression.literal(color.withValues(alpha: 0.45)),
                width: const Expression.literal(7),
              ),
          ],
          children: [
            WidgetLayer(
              allowInteraction: true,
              markers: [
                for (final c in clusters)
                  Marker(
                    point: Geographic(lon: c.lon, lat: c.lat),
                    size: const Size(_pin + 16, _pin + 16),
                    child: Semantics(
                      button: true,
                      label: [
                        if (c.isOneKind) l10n.mapKind(c.first.kind.name),
                        if (c.count > 1)
                          l10n.mapCluster(c.count)
                        else
                          c.first.title,
                        if (c.count == 1 && c.first.isClosed)
                          l10n.mapStopClosed,
                      ].join(', '),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _open(c),
                        child: Center(
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              if (c.isOneKind)
                                MapPin(
                                  kind: c.first.kind,
                                  isClosed: c.count == 1 && c.first.isClosed,
                                  symbol: c.count == 1
                                      ? mapSymbolOf(c.first)
                                      : null,
                                )
                              else
                                _Bundle(c.count),
                              if (c.count > 1 && c.isOneKind)
                                PositionedDirectional(
                                  top: -6,
                                  end: -8,
                                  child: _Count(c.count),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        // The licence asks for the credit in sight.
        PositionedDirectional(
          start: HzSpace.s8,
          bottom: HzSpace.s8 + MediaQuery.paddingOf(context).bottom,
          child: Material(
            color: theme.colors.surface.withValues(alpha: 0.85),
            borderRadius: const BorderRadius.all(
              Radius.circular(HzSoft.control),
            ),
            child: InkWell(
              onTap: () => openLink(
                context,
                ref,
                Uri.https('www.openstreetmap.org', '/copyright'),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: HzSpace.s8,
                  vertical: HzSpace.s4,
                ),
                child: Text(
                  l10n.mapAttribution,
                  style: horizontTextStyle(
                    HzType.callout,
                    theme.colors.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Places of several kinds in one spot: only how many.
class _Bundle extends StatelessWidget {
  const new(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = HorizontTheme.of(context).colors;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: _KalkarMapState._pin,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            shape: BoxShape.circle,
            border: Border.all(color: c.text, width: 1.5),
          ),
          child: Center(
            child: MediaQuery.withNoTextScaling(
              child: Text(
                count > 99 ? '99+' : '$count',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: c.text,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small count at a bundle's pin.
class _Count extends StatelessWidget {
  const new(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = HorizontTheme.of(context);
    final c = theme.colors;
    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minWidth: 20),
        padding: const EdgeInsets.symmetric(horizontal: HzSpace.s4),
        decoration: BoxDecoration(
          color: c.text,
          borderRadius: const BorderRadius.all(Radius.circular(10)),
          border: Border.all(color: c.surface, width: 1.5),
        ),
        child: Text(
          count > 99 ? '99+' : '$count',
          textAlign: TextAlign.center,
          // A count, not a measurement: the Kennung's size in the style's
          // face (Mona Sans in the soft style), with tabular figures.
          style: theme.kennung.copyWith(
            color: c.surface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

import 'package:horizont/horizont.dart';
import 'package:material_ui/material_ui.dart';

/// Height of the row with the grabber, as Material's.
const double _headHeight = 48;

/// Every sheet of the app opens through here, so all of them look and close
/// the same: grabber and [RoundCloseButton] in one row, [builder] below.
/// Lies over the navigation and stays clear of the status bar.
Future<void> showAppSheet(
  BuildContext context, {
  required WidgetBuilder builder,
}) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  useSafeArea: true,
  isScrollControlled: true,
  // Our own, with the close button beside it.
  showDragHandle: false,
  builder: (sheet) => Stack(
    children: [
      Padding(
        padding: const EdgeInsets.only(top: _headHeight),
        child: Builder(builder: builder),
      ),
      PositionedDirectional(
        top: 0,
        start: 0,
        end: 0,
        height: _headHeight,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: const Alignment(0, -0.5),
              child: Container(
                width: 36,
                height: 4,
                decoration: ShapeDecoration(
                  color: HorizontTheme.of(sheet).colors.lineStrong,
                  shape: const StadiumBorder(),
                ),
              ),
            ),
            PositionedDirectional(
              end: HzSpace.s8,
              child: RoundCloseButton(
                onPressed: () => Navigator.of(sheet).maybePop(),
              ),
            ),
          ],
        ),
      ),
    ],
  ),
);

/// The one way to close a sheet: a cross on a tinted circle, 44 to tap on
/// touch.
class RoundCloseButton extends StatelessWidget {
  const new({required this.onPressed, super.key});

  static const double _circle = 30;

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = HorizontTheme.of(context);
    final c = theme.colors;
    return IconButton(
      tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      icon: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: c.accentText.withValues(alpha: 0.10),
        ),
        child: SizedBox.square(
          dimension: theme.density == HorizontDensity.pointer
              ? HzSize.controlDesktop
              : _circle,
          child: Icon(
            HorizontSymbols.close,
            size: HzIconSize.row,
            color: c.accentText,
          ),
        ),
      ),
    );
  }
}

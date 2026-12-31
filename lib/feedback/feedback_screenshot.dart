// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'feedback.dart';
import 'feedback_model.dart' if (dart.library.io) 'feedback_model_io.dart';
import 'feedback_setup.dart';
import 'feedback_view.dart';

/// Offers after a screenshot to send it as feedback. The app draws the picture itself and needs no access to the
/// library. iPhone and iPad tell about it, Android since version 14 through FeedbackCrashes.kt.
abstract final class FeedbackScreenshot {
  static const _channel = MethodChannel('feedback/screenshots');
  static const _key = 'feedbackScreenshotOff';
  static final _store = FeedbackStore();

  /// Whether this system tells about screenshots at all.
  static final supported = ValueNotifier(false);
  static final on = ValueNotifier(true);

  /// For the switch in the settings: FeedbackTile has it, an app with rows of its own puts it below its row.
  static final changes = Listenable.merge([supported, on]);
  static String get label =>
      feedbackText('Nach einem Bildschirmfoto Feedback anbieten', 'Offer feedback after a screenshot');

  /// How many pages of the feedback are open: then the screenshot is probably meant for that one.
  static var open = 0;
  static OverlayEntry? _hint;

  /// FeedbackLog.start calls it.
  static Future<void> start() async {
    if (kIsWeb || !feedbackSetup.supported) return;
    try {
      on.value = await _store.getString(_key) != 'off';
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        supported.value = watchScreenshots(() => unawaited(offer()));
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        _channel.setMethodCallHandler((_) => offer());
        supported.value = await _channel.invokeMethod<bool>('watch') ?? false;
      }
    } on Object {
      // Then there is no hint, the settings still lead to the feedback.
    }
  }

  static Future<void> set(bool value) async {
    on.value = value;
    await _store.setString(_key, value ? '' : 'off');
  }

  static Future<void> offer() async {
    if (!on.value || open > 0) return;
    final navigator = _navigator(), overlay = navigator?.overlay;
    if (navigator == null || overlay == null) return;
    // A second picture must not show the hint of the first.
    if (_hint != null) {
      close();
      await WidgetsBinding.instance.endOfFrame;
    }
    final Uint8List picture;
    try {
      picture = await _picture();
    } on Object {
      return;
    }
    if (!navigator.mounted || open > 0) return;
    close();
    final hint = OverlayEntry(
      builder: (context) => _Hint(picture: picture, onTap: () => _open(navigator, picture)),
    );
    _hint = hint;
    overlay.insert(hint);
  }

  static void close() {
    _hint?.remove();
    _hint?.dispose();
    _hint = null;
  }

  static Future<void> _open(NavigatorState navigator, Uint8List picture) async {
    close();
    final gate = feedbackSetup.gate;
    if (gate != null && !await gate(navigator.context)) return;
    FeedbackFile? file;
    try {
      file = await FeedbackFile.prepare(picture);
    } on Object {
      // Then the form opens without it, a picture can still be chosen.
    }
    if (navigator.mounted && open == 0) await showFeedback(navigator.context, picture: file);
  }

  /// The outermost navigator: its overlay lies above everything in the app.
  static NavigatorState? _navigator() {
    NavigatorState? found;
    void look(Element e) {
      if (found != null) return;
      if (e case StatefulElement(state: final NavigatorState n)) {
        found = n;
      } else {
        e.visitChildren(look);
      }
    }

    WidgetsBinding.instance.rootElement?.visitChildren(look);
    return found;
  }

  /// What the app shows right now, without the bars of the system.
  static Future<Uint8List> _picture() async {
    final view = RendererBinding.instance.renderViews.first;
    // ignore: invalid_use_of_protected_member
    final layer = view.layer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & view.size * view.configuration.devicePixelRatio);
    try {
      return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }
}

class _Hint extends StatefulWidget {
  const _Hint({required this.picture, required this.onTap});
  final Uint8List picture;
  final VoidCallback onTap;

  @override
  State<_Hint> createState() => _HintState();
}

class _HintState extends State<_Hint> {
  final _hide = Timer(const Duration(seconds: 10), FeedbackScreenshot.close);

  @override
  void dispose() {
    _hide.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      left: 16,
      right: 16,
      child: Center(
        child: Semantics(
          liveRegion: true,
          button: true,
          child: Material(
            color: theme.colorScheme.surfaceContainerHigh,
            elevation: 6,
            // On dark ground the shadow alone does not set it apart.
            shape: StadiumBorder(side: BorderSide(color: theme.colorScheme.outlineVariant)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.memory(widget.picture, width: 30, height: 40, cacheHeight: 160, fit: BoxFit.cover),
                    ),
                    Flexible(
                      child: Text(
                        feedbackText('Feedback dazu geben?', 'Send feedback on this?'),
                        style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSurface),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 20, color: theme.colorScheme.onSurfaceVariant),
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

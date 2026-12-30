// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'feedback_model.dart' if (dart.library.io) 'feedback_model_io.dart';
import 'feedback_style.dart';
import 'feedback_view.dart' show feedbackText;

/// What the system says about crashes and hangs of this app: places in the code, no content. Apple's systems are asked
/// directly, Android through FeedbackCrashes.kt; elsewhere there is nothing to ask.
abstract final class FeedbackCrashes {
  static const _channel = MethodChannel('feedback/crashes');

  static bool get _apple =>
      defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS;
  static bool get supported => !kIsWeb && (_apple || defaultTargetPlatform == TargetPlatform.android);

  /// Apple only collects for an app that has asked once; FeedbackLog.start calls it.
  static void start() {
    if (supported && _apple) watchCrashes();
  }

  static Future<List<Object?>?> read() async {
    final all = _apple ? readCrashes() : await _channel.invokeListMethod<Object?>('read');
    return all == null || all.isEmpty ? null : all;
  }

  static FeedbackPart get part => FeedbackPart(
    id: 'crashes',
    title: feedbackText('Abstürze', 'Crashes'),
    detail: feedbackText(
      'Berichte des Systems über Abstürze und Hänger dieser App.',
      'System reports about crashes and hangs of this app.',
    ),
    icon: Icons.warning_amber_rounded,
    preview: (content) => FeedbackPreview(facts: {feedbackText('Berichte', 'Reports'): (content as List).length}),
    content: read,
  );
}

// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'feedback.dart';
import 'feedback_model.dart' if (dart.library.io) 'feedback_model_io.dart';
import 'feedback_view.dart' show feedbackText;

/// How the app looks right now and how smoothly it ran. Many reports are about contrast, text size, the width of the
/// window or stutter.
abstract final class FeedbackDevice {
  static final _read = readDevice();

  /// Such as iPhone18,1 or Google Pixel 9, and iOS 27.3 or Android 16 (API 36).
  static final model = _read.model ?? defaultTargetPlatform.name;
  static final system = _read.system ?? 'web';

  static const _keep = 15;
  static final _minutes = <({int minute, int frames, int slow, int worst})>[];
  static var _started = false;

  /// Counts the frames of every minute; [FeedbackLog.start] calls it.
  static void start() {
    if (_started) return;
    _started = true;
    SchedulerBinding.instance.addTimingsCallback(count);
  }

  @visibleForTesting
  static void count(List<FrameTiming> timings) {
    final minute = DateTime.now().millisecondsSinceEpoch ~/ 60000;
    var (frames, slow, worst) = (0, 0, 0);
    if (_minutes.lastOrNull case final last? when last.minute == minute) {
      (frames, slow, worst) = (last.frames, last.slow, last.worst);
      _minutes.removeLast();
    }
    for (final t in timings) {
      // The time the work took, not the wait for the screen.
      final ms = (t.buildDuration + t.rasterDuration).inMilliseconds;
      frames++;
      if (ms > 32) slow++;
      if (ms > worst) worst = ms;
    }
    _minutes.add((minute: minute, frames: frames, slow: slow, worst: worst));
    if (_minutes.length > _keep) _minutes.removeAt(0);
  }

  static Map<String, Object?> get state {
    final d = PlatformDispatcher.instance, view = d.views.firstOrNull, a = d.accessibilityFeatures;
    return {
      ...FeedbackReports.meta,
      if (_read.memory case final bytes?) 'memoryGB': (bytes / (1 << 30)).toStringAsFixed(1),
      if (view != null) ...{
        'size': [
          (view.physicalSize.width / view.devicePixelRatio).round(),
          (view.physicalSize.height / view.devicePixelRatio).round(),
        ],
        'dpr': view.devicePixelRatio,
        'refreshRate': view.display.refreshRate.round(),
      },
      'dark': d.platformBrightness == Brightness.dark,
      'textScale': d.textScaleFactor,
      'highContrast': a.highContrast,
      'boldText': a.boldText,
      'reduceMotion': a.disableAnimations || a.reduceMotion,
      'screenReader': a.accessibleNavigation,
      'locale': '${d.locale}',
      'utcOffset': DateTime.now().timeZoneOffset.inMinutes,
      // Minute, frames drawn, slower than 32 ms, slowest in ms.
      'frames': [
        for (final m in _minutes)
          [DateTime.fromMillisecondsSinceEpoch(m.minute * 60000).toUtc().toIso8601String(), m.frames, m.slow, m.worst],
      ],
    };
  }

  /// The parts of [state] worth a look in a preview.
  static Map<String, Object?> facts(Map<Object?, Object?> content) {
    final frames = (content['frames'] as List? ?? const []).cast<List<Object?>>();
    final all = frames.fold(0, (n, f) => n + (f[1] as int)), slow = frames.fold(0, (n, f) => n + (f[2] as int));
    return {
      feedbackText('Modell', 'Model'): content['device'],
      feedbackText('System', 'System'): content['system'],
      if (content['size'] case final List<Object?> size) feedbackText('Fenster', 'Window'): size.join(' × '),
      feedbackText('Textgröße', 'Text size'): '${((content['textScale'] as num) * 100).round()} %',
      if (all > 0) feedbackText('Ruckelnde Bilder', 'Slow frames'): '${(slow * 100 / all).toStringAsFixed(1)} %',
    };
  }
}

// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.
import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'feedback.dart';
import 'feedback_crashes.dart';
import 'feedback_device.dart';
import 'feedback_screenshot.dart';
import 'feedback_setup.dart';
import 'feedback_style.dart';
import 'feedback_view.dart';

/// What the app did last, for the diagnosis. It stays on the device, survives a crash, and only goes along when
/// somebody attaches the diagnosis.
///
/// It never tells what somebody typed: [note] takes fixed words from the code, and `detail` is for states and
/// numbers only, never for names, places or searches.
abstract final class FeedbackLog {
  static const _limit = 200;
  static const _keep = Duration(days: 1);
  static const _key = 'feedbackSteps';
  static final _steps = <({DateTime at, String what, String? detail})>[];
  static FeedbackStore? _store;
  static AppLifecycleListener? _life;
  static var _writing = false, _dirty = false;

  static void note(String what, [Object? detail]) {
    final now = DateTime.now(), text = detail?.toString();
    // The same again right away tells nothing new.
    if (_steps.lastOrNull case final last?
        when last.what == what && last.detail == text && now.difference(last.at).inMilliseconds < 1000) {
      return;
    }
    _steps.add((at: now, what: what, detail: text != null && text.length > 600 ? text.substring(0, 600) : text));
    if (_steps.length > _limit) _steps.removeRange(0, _steps.length - _limit);
    unawaited(_save());
  }

  /// Call once in main(): keeps the steps over a restart, and notes errors of the app and when it comes and goes.
  static Future<void> start() async {
    if (_life != null || !feedbackSetup.supported) return;
    _life = AppLifecycleListener(onResume: () => note('front'), onHide: () => note('back'));
    final flutter = FlutterError.onError;
    FlutterError.onError = (d) {
      _error(d.exception, d.stack);
      flutter?.call(d);
    };
    final platform = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (e, s) {
      _error(e, s);
      return platform?.call(e, s) ?? false;
    };
    try {
      final store = FeedbackStore();
      _steps.insertAll(0, decode(await store.getString(_key)));
      _store = store;
    } on Object {
      // Without a store the steps last until the app ends.
    }
    FeedbackDevice.start();
    FeedbackCrashes.start();
    unawaited(FeedbackScreenshot.start());
    note('start', FeedbackReports.meta['version']);
  }

  /// Only the kind of an error and where it happened: its message may quote what somebody typed.
  static void _error(Object e, StackTrace? s) =>
      note('error', [e.runtimeType, ...?s?.toString().trim().split('\n').take(5)].join('\n'));

  static List<({DateTime at, String what, String? detail})> decode(String? text) {
    try {
      final since = DateTime.now().subtract(_keep);
      return [
        for (final step in jsonDecode(text ?? '[]') as List)
          if (step case [final int at, final String what, final String? detail])
            if (DateTime.fromMillisecondsSinceEpoch(at) case final t when t.isAfter(since))
              (at: t, what: what, detail: detail),
      ];
    } on Object {
      return const [];
    }
  }

  static Future<void> _save() async {
    final store = _store;
    _dirty = true;
    if (store == null || _writing) return;
    _writing = true;
    try {
      while (_dirty) {
        _dirty = false;
        await store.setString(
          _key,
          jsonEncode([
            for (final s in _steps) [s.at.millisecondsSinceEpoch, s.what, s.detail],
          ]),
        );
      }
    } on Object {
      // The next step tries again.
    } finally {
      _writing = false;
    }
  }

  static FeedbackPart get part => FeedbackPart(
    id: 'steps',
    title: feedbackText('Letzte Schritte', 'Last steps'),
    detail: feedbackText(
      'Was die App zuletzt getan hat und was dabei scheiterte, höchstens einen Tag zurück. Ohne deine Eingaben.',
      'What the app did last and what failed, one day back at most. Without anything you typed.',
      'Was die App zuletzt getan hat und was dabei scheiterte, höchstens einen Tag zurück. Ohne Ihre Eingaben.',
    ),
    icon: Icons.checklist_rounded,
    preview: (content) {
      final all = (content as List).cast<Map<String, Object?>>();
      return FeedbackPreview(
        facts: {feedbackText('Einträge', 'Entries'): all.length},
        list: [
          for (final s in all.skip(all.length > 4 ? all.length - 4 : 0))
            [
              DateTime.parse('${s['at']}').toLocal().toString().substring(11, 16),
              s['what'],
              if (s['detail'] case final d?) '$d'.split('\n').first,
            ].join('  '),
        ],
      );
    },
    content: () async {
      final since = DateTime.now().subtract(_keep);
      return [
        for (final s in _steps)
          if (s.at.isAfter(since)) {'at': s.at.toUtc().toIso8601String(), 'what': s.what, 'detail': ?s.detail},
      ];
    },
  );
}

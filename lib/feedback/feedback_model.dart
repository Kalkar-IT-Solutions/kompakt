// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.
import 'dart:js_interop';

import 'feedback_agent.dart';

@JS('navigator.userAgent')
external String get _agent;

/// In a browser its name and the system below it; the other half is feedback_model_io.dart.
({String? model, String? system, int? memory}) readDevice() {
  final (browser, system) = readAgent(_agent);
  return (model: browser, system: system, memory: null);
}

/// There are no reports about crashes.
void watchCrashes() {}
List<Object?>? readCrashes() => null;

/// It does not tell about screenshots.
bool watchScreenshots(void Function() taken) => false;

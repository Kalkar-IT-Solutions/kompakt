// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.

/// There is no model to ask for in a browser; the other half is feedback_model_io.dart.
({String? model, String? system, int? memory}) readDevice() => (model: null, system: null, memory: null);

/// Nor are there reports about crashes.
void watchCrashes() {}
List<Object?>? readCrashes() => null;

/// Nor does it tell about screenshots.
bool watchScreenshots(void Function() taken) => false;

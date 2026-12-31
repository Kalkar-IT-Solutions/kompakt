// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.
import 'package:material_ui/material_ui.dart';

/// Everything about the feedback that belongs to one app; it lives in its feedback_setup.dart.
class FeedbackSetup {
  const FeedbackSetup({
    required this.app,
    required this.name,
    required this.version,
    required this.german,
    required this.style,
    required this.kept,
    this.hint,
    this.beta,
    this.store,
    this.supported = true,
    this.web = false,
    this.device,
    this.formal = false,
    this.gate,
    this.parts = _none,
  });

  /// The app as the server knows it.
  final String app;
  final String name;
  final String version;
  final bool Function() german;
  final FeedbackStyle Function(BuildContext) style;

  /// One sentence about what the app does not send.
  final String Function() kept;

  /// Shown as soon as a picture is attached; better names what is private in this app.
  final String Function()? hint;

  /// The way into the beta and to the store on this platform.
  final Uri? beta;
  final Uri? store;
  final bool supported;

  /// Whether it is there in a browser too.
  final bool web;

  /// What the app runs on, where that says more than the model.
  final String? Function()? device;

  /// Whether German texts say "Sie".
  final bool formal;

  /// Asked before the feedback opens from outside its page, for a parental gate.
  final Future<bool> Function(BuildContext)? gate;

  /// What the diagnosis offers right now; without any the button is not there.
  final List<FeedbackPart> Function() parts;
  static List<FeedbackPart> _none() => const [];
}

/// One part of the diagnosis somebody can attach to a report.
class FeedbackPart {
  const FeedbackPart({
    required this.id,
    required this.title,
    required this.detail,
    required this.icon,
    required this.content,
    this.preview,
    this.personal = false,
    this.extra = false,
  });
  final String id;
  final String title;

  /// What is in it, in one sentence.
  final String detail;
  final IconData icon;

  /// Tells something about the person, such as names: off until switched on.
  final bool personal;

  /// Tells nothing about anybody but only helps with certain reports, or is large: off at first as well.
  final bool extra;

  bool get isOn => !personal && !extra;

  /// Anything JSON can hold; null if there is nothing right now.
  final Future<Object?> Function() content;

  /// Makes a rough preview of the content; it is shown below the part while that is on.
  final FeedbackPreview Function(Object content)? preview;
}

/// What a part holds right now, at a glance.
class FeedbackPreview {
  const FeedbackPreview({this.facts = const {}, this.list = const []});
  final Map<String, Object?> facts;
  final List<String> list;
}

/// How the feedback looks in one app. Everything else follows its theme.
class FeedbackStyle {
  const FeedbackStyle({
    required this.fill,
    required this.onFill,
    required this.text,
    required this.highlight,
    this.line = 2.5,
    this.dash,
    this.corner = 18,
    this.start = Icons.send_rounded,
    this.heading,
  });

  /// Buttons and steps reached.
  final Color fill;
  final Color onFill;

  /// Main colour for text and icons on the page.
  final Color text;

  /// Sparingly: the dot at what is new.
  final Color highlight;

  /// The line between the steps of a report: its width, and dashes if given.
  final double line;
  final (double on, double off)? dash;
  final double corner;

  /// Icon of the first step.
  final IconData start;
  final TextStyle? heading;
}

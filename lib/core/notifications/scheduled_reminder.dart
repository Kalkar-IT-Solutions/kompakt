import 'package:flutter/foundation.dart';

/// A notification the device should show at [fireAt], local wall-clock
/// time. The id folds in time and text, so an edit is a new id: the old
/// one is cancelled, the new one scheduled.
@immutable
class ScheduledReminder {
  new({required this.fireAt, required this.title, required this.body})
    : id = reminderId('$fireAt|$title|$body');

  final int id;
  final DateTime fireAt;
  final String title;
  final String body;

  @override
  bool operator ==(Object other) =>
      other is ScheduledReminder &&
      other.id == id &&
      other.fireAt == fireAt &&
      other.title == title &&
      other.body == body;

  @override
  int get hashCode => id;
}

/// A stable 31-bit id for [key] (FNV-1a); `String.hashCode` may differ
/// between runs.
int reminderId(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}

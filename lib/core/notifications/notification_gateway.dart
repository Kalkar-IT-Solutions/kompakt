import 'package:kalkar_kompakt/core/notifications/scheduled_reminder.dart';

/// The device's notification centre. Only [syncReminders] schedules or
/// cancels; features describe what they want, never call this directly.
abstract interface class NotificationGateway {
  /// Whether this platform can show scheduled notifications at all (not
  /// the web).
  bool get isSupported;

  /// Asks the user once; true when notifications may be shown.
  Future<bool> requestPermission();

  Future<void> schedule(ScheduledReminder reminder);

  Future<void> cancel(int id);

  /// The ids the device holds; a cache of what the app wants.
  Future<Set<int>> pendingIds();
}

/// For platforms without local notifications.
final class UnsupportedNotificationGateway implements NotificationGateway {
  const new();

  @override
  bool get isSupported => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> schedule(ScheduledReminder reminder) async {}

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<Set<int>> pendingIds() async => const {};
}

/// Holds reminders in a map; for tests.
final class FakeNotificationGateway implements NotificationGateway {
  new({this.isPermitted = true});

  bool isPermitted;
  final Map<int, ScheduledReminder> pending = {};

  @override
  bool get isSupported => true;

  @override
  Future<bool> requestPermission() async => isPermitted;

  @override
  Future<void> schedule(ScheduledReminder reminder) async =>
      pending[reminder.id] = reminder;

  @override
  Future<void> cancel(int id) async => pending.remove(id);

  @override
  Future<Set<int>> pendingIds() async => pending.keys.toSet();
}

/// The one way reminders reach the device: cancels what is no longer
/// wanted, schedules what is missing. Unchanged input changes nothing.
Future<void> syncReminders(
  NotificationGateway gateway,
  List<ScheduledReminder> desired,
) async {
  if (!gateway.isSupported) return;
  final current = await gateway.pendingIds();
  final wanted = {for (final r in desired) r.id};
  for (final id in current.difference(wanted)) {
    await gateway.cancel(id);
  }
  for (final reminder in desired) {
    if (!current.contains(reminder.id)) await gateway.schedule(reminder);
  }
}

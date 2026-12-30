import 'package:kalkar_kompakt/core/notifications/scheduled_reminder.dart';
import 'package:kalkar_kompakt/features/waste/waste_calendar.dart';

/// When the reminder comes: the evening before, at this hour.
const int wasteReminderHour = 19;

/// iOS keeps at most 64 pending notifications; stay well below and refill
/// on every start.
const int _budget = 50;

/// The reminders for [pickups]: one per pickup day at 19:00 the evening
/// before, those still ahead of [now], nearest first. Pure.
List<ScheduledReminder> wasteReminders({
  required List<WastePickup> pickups,
  required DateTime now,
  required String Function(WastePickup pickup) title,
  required String body,
}) => [
  for (final p in pickups)
    if (p.date.addDays(-1).atLocal(wasteReminderHour) case final fireAt
        when fireAt.isAfter(now))
      ScheduledReminder(fireAt: fireAt, title: title(p), body: body),
].take(_budget).toList();

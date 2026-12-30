import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:kalkar_kompakt/core/notifications/notification_gateway.dart';
import 'package:kalkar_kompakt/core/notifications/scheduled_reminder.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Local notifications on Android and iOS. The only file that imports
/// flutter_local_notifications and timezone.
final class FlnNotificationGateway implements NotificationGateway {
  new({required this.channelName});

  /// The Android channel's name, as the user sees it in the settings.
  final String channelName;

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> _init() => _ready ??= () async {
    tz_data.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    await _plugin.initialize(
      settings: const InitializationSettings(
        // White on clear: Android draws only the shape in the status bar.
        android: AndroidInitializationSettings('ic_stat_kompakt'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }();

  @override
  bool get isSupported => true;

  @override
  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final granted =
        await android?.requestNotificationsPermission() ??
        await ios?.requestPermissions(alert: true, sound: true) ??
        false;
    return granted;
  }

  @override
  Future<void> schedule(ScheduledReminder reminder) async {
    await _init();
    final at = reminder.fireAt;
    await _plugin.zonedSchedule(
      id: reminder.id,
      title: reminder.title,
      body: reminder.body,
      // Wall-clock time in the device's zone, right across DST changes.
      scheduledDate: tz.TZDateTime(
        tz.local,
        at.year,
        at.month,
        at.day,
        at.hour,
        at.minute,
      ),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails('waste', channelName),
        iOS: const DarwinNotificationDetails(),
      ),
      // No exact alarms: a few minutes late is fine for "tomorrow".
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(int id) async {
    await _init();
    await _plugin.cancel(id: id);
  }

  @override
  Future<Set<int>> pendingIds() async {
    await _init();
    final pending = await _plugin.pendingNotificationRequests();
    return {for (final p in pending) p.id};
  }
}

/// The gateway for this platform: none on the web.
NotificationGateway platformNotificationGateway(String channelName) => kIsWeb
    ? const UnsupportedNotificationGateway()
    : FlnNotificationGateway(channelName: channelName);

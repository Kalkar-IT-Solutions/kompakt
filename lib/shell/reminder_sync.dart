import 'dart:developer' as developer;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/features/waste/waste_providers.dart';

/// Keeps the device's reminders in line with the waste calendar: on start,
/// on every change and whenever the app comes back. Wraps the whole app.
class ReminderSync extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<ReminderSync> createState() => _ReminderSyncState();
}

class _ReminderSyncState extends ConsumerState<ReminderSync> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(wasteReminderSyncProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(wasteReminderSyncProvider, (_, next) {
      if (next case AsyncError(:final error, :final stackTrace)) {
        developer.log(
          'Reminder sync failed',
          name: 'reminders',
          error: error,
          stackTrace: stackTrace,
        );
      }
    });
    return widget.child;
  }
}

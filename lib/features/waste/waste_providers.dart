import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kalkar_kompakt/core/calendar_date.dart';
import 'package:kalkar_kompakt/core/clock.dart';
import 'package:kalkar_kompakt/core/language.dart';
import 'package:kalkar_kompakt/core/notifications/fln_notification_gateway.dart';
import 'package:kalkar_kompakt/core/notifications/notification_gateway.dart';
import 'package:kalkar_kompakt/core/result.dart';
import 'package:kalkar_kompakt/features/waste/waste_calendar.dart';
import 'package:kalkar_kompakt/features/waste/waste_calendar_repository.dart';
import 'package:kalkar_kompakt/features/waste/waste_reminders.dart';
import 'package:kalkar_kompakt/features/waste/waste_settings.dart';
import 'package:kalkar_kompakt/l10n/gen/app_localizations.dart';

/// The bundled waste calendar; an `AsyncError` with a `FetchFailure` when
/// it cannot be read.
final wasteCalendarProvider = FutureProvider<WasteCalendar>((ref) async {
  final result = await ref.watch(wasteCalendarRepositoryProvider).load();
  return switch (result) {
    Ok(:final value) => value,
    Err(:final failure) => throw failure,
  };
});

final notificationGatewayProvider = Provider<NotificationGateway>(
  (ref) => platformNotificationGateway(
    lookupAppLocalizations(ref.read(appLocaleProvider)).wasteChannel,
  ),
);

/// The outcome of switching the reminder on.
enum ReminderSwitchOutcome { on, off, denied }

/// The waste page's choices: district and reminder. Saves first, then
/// shows; the reminders follow through [wasteReminderSyncProvider].
class WasteSettingsNotifier extends AsyncNotifier<WasteSettings> {
  WasteSettingsRepository get _repo =>
      ref.read(wasteSettingsRepositoryProvider);

  @override
  Future<WasteSettings> build() => _repo.load();

  Future<void> selectDistrict(String districtId) =>
      _save((s) => s.copyWith(districtId: districtId));

  Future<void> showOptional({required bool isShown}) =>
      _save((s) => s.copyWith(isOptionalShown: isShown));

  /// Switches the reminder; asks for permission first when turning it on.
  Future<ReminderSwitchOutcome> setReminder({required bool isOn}) async {
    final gateway = ref.read(notificationGatewayProvider);
    if (isOn && !await gateway.requestPermission()) {
      return ReminderSwitchOutcome.denied;
    }
    if (!ref.mounted) return ReminderSwitchOutcome.off;
    await _save((s) => s.copyWith(isReminderOn: isOn));
    return isOn ? ReminderSwitchOutcome.on : ReminderSwitchOutcome.off;
  }

  Future<void> _save(WasteSettings Function(WasteSettings) change) async {
    final current = state.value ?? await future;
    final next = change(current);
    await _repo.save(next);
    if (ref.mounted) state = AsyncData(next);
  }
}

final wasteSettingsProvider =
    AsyncNotifierProvider<WasteSettingsNotifier, WasteSettings>(
      WasteSettingsNotifier.new,
    );

/// The next pickups of the chosen district from today on; empty without a
/// district.
final upcomingPickupsProvider = FutureProvider<List<WastePickup>>((ref) async {
  final calendar = await ref.watch(wasteCalendarProvider.future);
  final settings = await ref.watch(wasteSettingsProvider.future);
  final district = settings.districtId;
  if (district == null || calendar.district(district) == null) return const [];
  final today = CalendarDate.of(ref.watch(clockProvider).now());
  return calendar.pickups(
    district,
    from: today,
    includeOptional: settings.isOptionalShown,
  );
});

/// Brings the device's reminders in line with calendar and settings. Watched
/// by the shell; refreshed on every start and resume.
final wasteReminderSyncProvider = FutureProvider<void>((ref) async {
  final gateway = ref.watch(notificationGatewayProvider);
  if (!gateway.isSupported) return;
  final settings = await ref.watch(wasteSettingsProvider.future);
  final calendar = await ref.watch(wasteCalendarProvider.future);
  final district = calendar.district(settings.districtId);
  final pickups = await ref.watch(upcomingPickupsProvider.future);
  final l10n = lookupAppLocalizations(ref.watch(appLocaleProvider));
  final desired = settings.isReminderOn && district != null
      ? wasteReminders(
          pickups: pickups,
          now: ref.read(clockProvider).now(),
          title: (p) => l10n.wasteReminderTitle(
            p.types.map((t) => t.nameIn(l10n.localeName)).join(', '),
          ),
          body: l10n.wasteReminderBody(district.nameIn(l10n.localeName)),
        )
      : const <Never>[];
  await syncReminders(gateway, desired);
});

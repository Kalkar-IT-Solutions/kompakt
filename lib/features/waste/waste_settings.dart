import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the user chose on the waste page.
@immutable
class WasteSettings {
  const new({
    this.districtId,
    this.isReminderOn = false,
    this.isOptionalShown = false,
  });

  final String? districtId;

  /// Whether a reminder comes the evening before each pickup.
  final bool isReminderOn;

  /// Whether optional types (weekly, four-weekly) are listed too.
  final bool isOptionalShown;

  WasteSettings copyWith({
    String? districtId,
    bool? isReminderOn,
    bool? isOptionalShown,
  }) => WasteSettings(
    districtId: districtId ?? this.districtId,
    isReminderOn: isReminderOn ?? this.isReminderOn,
    isOptionalShown: isOptionalShown ?? this.isOptionalShown,
  );

  @override
  bool operator ==(Object other) =>
      other is WasteSettings &&
      other.districtId == districtId &&
      other.isReminderOn == isReminderOn &&
      other.isOptionalShown == isOptionalShown;

  @override
  int get hashCode => Object.hash(districtId, isReminderOn, isOptionalShown);
}

/// Where [WasteSettings] live: the device, never a server.
abstract interface class WasteSettingsRepository {
  Future<WasteSettings> load();

  Future<void> save(WasteSettings settings);
}

final class PrefsWasteSettingsRepository implements WasteSettingsRepository {
  new(this._prefs);

  static const _district = 'waste.district';
  static const _reminder = 'waste.reminder';
  static const _optional = 'waste.optional';

  final SharedPreferencesAsync _prefs;

  @override
  Future<WasteSettings> load() async => WasteSettings(
    districtId: await _prefs.getString(_district),
    isReminderOn: await _prefs.getBool(_reminder) ?? false,
    isOptionalShown: await _prefs.getBool(_optional) ?? false,
  );

  @override
  Future<void> save(WasteSettings settings) async {
    final district = settings.districtId;
    if (district == null) {
      await _prefs.remove(_district);
    } else {
      await _prefs.setString(_district, district);
    }
    await _prefs.setBool(_reminder, settings.isReminderOn);
    await _prefs.setBool(_optional, settings.isOptionalShown);
  }
}

/// Keeps the settings in memory; for tests and goldens.
final class InMemoryWasteSettingsRepository implements WasteSettingsRepository {
  new([this.stored = const WasteSettings()]);

  WasteSettings stored;

  @override
  Future<WasteSettings> load() async => stored;

  @override
  Future<void> save(WasteSettings settings) async => stored = settings;
}

final wasteSettingsRepositoryProvider = Provider<WasteSettingsRepository>(
  (ref) => PrefsWasteSettingsRepository(SharedPreferencesAsync()),
);

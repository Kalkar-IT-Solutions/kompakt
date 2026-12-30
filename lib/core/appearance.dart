import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Light, dark or like the device; kept on the device.
abstract interface class AppearanceRepository {
  Future<ThemeMode> load();

  Future<void> save(ThemeMode mode);
}

final class PrefsAppearanceRepository implements AppearanceRepository {
  new(this._prefs);

  static const _key = 'app.appearance';

  final SharedPreferencesAsync _prefs;

  @override
  Future<ThemeMode> load() async {
    final name = await _prefs.getString(_key);
    return ThemeMode.values.where((m) => m.name == name).firstOrNull ??
        ThemeMode.system;
  }

  @override
  Future<void> save(ThemeMode mode) => _prefs.setString(_key, mode.name);
}

final class InMemoryAppearanceRepository implements AppearanceRepository {
  new([this.stored = ThemeMode.system]);

  ThemeMode stored;

  @override
  Future<ThemeMode> load() async => stored;

  @override
  Future<void> save(ThemeMode mode) async => stored = mode;
}

final appearanceRepositoryProvider = Provider<AppearanceRepository>(
  (ref) => PrefsAppearanceRepository(SharedPreferencesAsync()),
);

/// The user's choice. Saves first, then shows.
class AppearanceNotifier extends AsyncNotifier<ThemeMode> {
  @override
  Future<ThemeMode> build() => ref.read(appearanceRepositoryProvider).load();

  Future<void> choose(ThemeMode mode) async {
    await ref.read(appearanceRepositoryProvider).save(mode);
    if (ref.mounted) state = AsyncData(mode);
  }
}

final appearanceProvider = AsyncNotifierProvider<AppearanceNotifier, ThemeMode>(
  AppearanceNotifier.new,
);

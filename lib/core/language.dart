import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The language the user picked; [system] follows the device.
enum AppLanguage {
  system,
  de,
  en;

  static AppLanguage fromCode(String? code) =>
      values.where((l) => l.name == code).firstOrNull ?? system;
}

/// The language the app shows for [choice] on a device set to [device]:
/// German on a German device, English on any other. Many people in Kalkar
/// read English more easily than German, whatever their phone is set to.
Locale resolveAppLocale(AppLanguage choice, Locale device) => switch (choice) {
  AppLanguage.de => const Locale('de'),
  AppLanguage.en => const Locale('en'),
  AppLanguage.system =>
    device.languageCode == 'de' ? const Locale('de') : const Locale('en'),
};

abstract interface class LanguageRepository {
  Future<AppLanguage> load();

  Future<void> save(AppLanguage language);
}

final class PrefsLanguageRepository implements LanguageRepository {
  new(this._prefs);

  static const _key = 'app.language';

  final SharedPreferencesAsync _prefs;

  @override
  Future<AppLanguage> load() async =>
      AppLanguage.fromCode(await _prefs.getString(_key));

  @override
  Future<void> save(AppLanguage language) =>
      _prefs.setString(_key, language.name);
}

final class InMemoryLanguageRepository implements LanguageRepository {
  new([this.stored = AppLanguage.system]);

  AppLanguage stored;

  @override
  Future<AppLanguage> load() async => stored;

  @override
  Future<void> save(AppLanguage language) async => stored = language;
}

final languageRepositoryProvider = Provider<LanguageRepository>(
  (ref) => PrefsLanguageRepository(SharedPreferencesAsync()),
);

/// The user's choice. Saves first, then shows.
class LanguageNotifier extends AsyncNotifier<AppLanguage> {
  @override
  Future<AppLanguage> build() => ref.read(languageRepositoryProvider).load();

  Future<void> choose(AppLanguage language) async {
    await ref.read(languageRepositoryProvider).save(language);
    if (ref.mounted) state = AsyncData(language);
  }
}

final languageProvider = AsyncNotifierProvider<LanguageNotifier, AppLanguage>(
  LanguageNotifier.new,
);

/// The device's language; tests override it.
final deviceLocaleProvider = Provider<Locale>(
  (ref) => PlatformDispatcher.instance.locale,
);

/// The language the app shows now, for widgets and for what runs outside
/// them (notification texts).
final appLocaleProvider = Provider<Locale>(
  (ref) => resolveAppLocale(
    ref.watch(languageProvider).value ?? AppLanguage.system,
    ref.watch(deviceLocaleProvider),
  ),
);

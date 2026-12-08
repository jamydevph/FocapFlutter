import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  PreferencesService(this._prefs);

  static const loggedInKey = 'logged_in';
  static const themeModeKey = 'theme_mode';
  static const endSoundKey = 'end_sound';

  static const _accountKeys = [loggedInKey, themeModeKey, endSoundKey];

  static const legacyAccountKeys = [
    'first_name',
    'last_name',
    'device_id',
    'user_id',
  ];

  static const keys = {..._accountKeys, ...legacyAccountKeys};

  static Future<PreferencesService> open() async => PreferencesService(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(allowList: keys),
    ),
  );

  final SharedPreferencesWithCache _prefs;

  bool get loggedIn => _prefs.getBool(loggedInKey) ?? false;

  Future<void> setLoggedIn(bool value) => _prefs.setBool(loggedInKey, value);

  ThemeMode get themeMode => switch (_prefs.getString(themeModeKey)) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  Future<void> setThemeMode(ThemeMode mode) =>
      _prefs.setString(themeModeKey, switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'auto',
      });

  bool get endSound => _prefs.getBool(endSoundKey) ?? true;

  Future<void> setEndSound(bool value) => _prefs.setBool(endSoundKey, value);

  Future<void> clearAccountValues() async {
    for (final key in _accountKeys) {
      await _prefs.remove(key);
    }
  }

  Map<String, String> legacyAccountValues() => {
    for (final key in legacyAccountKeys) key: ?_prefs.getString(key),
  };

  Future<void> removeLegacyAccountValues() async {
    for (final key in legacyAccountKeys) {
      await _prefs.remove(key);
    }
  }
}

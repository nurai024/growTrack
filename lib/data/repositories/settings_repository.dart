import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/enums.dart';
import '../database/app_database.dart';
import '../database/daos/settings_dao.dart';

/// Settings live in both stores on purpose:
/// * SharedPreferences for fast, synchronous startup values (theme, onboarding).
/// * Drift for the queryable settings row required by the specification.
class SettingsRepository {
  SettingsRepository(this._dao, this._db, this._prefs);

  final SettingsDao _dao;
  final AppDatabase _db;
  final SharedPreferences _prefs;

  Stream<UserSetting?> watchSettings() => _dao.watchSettings();

  Future<UserSetting> ensureRow() => _dao.ensureRow();

  // --- Synchronous startup values read from SharedPreferences ---------------

  ThemePreference get theme {
    final stored = _prefs.getInt(AppConstants.prefThemeMode);
    return stored == null
        ? ThemePreference.dark
        : ThemePreference.fromDb(stored);
  }

  bool get onboardingDone =>
      _prefs.getBool(AppConstants.prefOnboardingDone) ?? false;

  String? get signedInUsername =>
      _prefs.getString(AppConstants.prefSignedInUser);

  bool get hasSignedInUser => signedInUsername != null;

  // --- Writes ---------------------------------------------------------------

  Future<void> setTheme(ThemePreference preference) async {
    await _prefs.setInt(AppConstants.prefThemeMode, preference.dbValue);
    await _dao.setTheme(preference);
  }

  Future<void> setOnboardingDone(bool done) async {
    await _prefs.setBool(AppConstants.prefOnboardingDone, done);
    await _dao.setOnboardingDone(done);
  }

  Future<void> setUsername(String username) =>
      _dao.setUsername(username.trim());

  Future<void> setSignedInUser(String? username) async {
    if (username == null) {
      await _prefs.remove(AppConstants.prefSignedInUser);
    } else {
      await _prefs.setString(AppConstants.prefSignedInUser, username);
    }
  }

  Future<void> setReminders({
    bool? tasks,
    bool? journal,
    bool? mood,
    String? time,
  }) =>
      _dao.setReminders(tasks: tasks, journal: journal, mood: mood, time: time);

  Future<void> resetStatistics() => _db.resetStatistics();

  Future<void> resetEverything() async {
    await _db.resetEverything();
    await _prefs.remove(AppConstants.prefOnboardingDone);
    await _prefs.remove(AppConstants.prefSignedInUser);
    await _prefs.remove(AppConstants.prefCachedQuote);
  }
}

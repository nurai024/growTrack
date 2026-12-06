import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/enums.dart';
import '../../domain/reminder_policy.dart';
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

  /// Mirrors a restored settings row into SharedPreferences so theme, profile
  /// and onboarding changes from a backup take effect without a restart.
  Future<void> applyRestoredSettings(UserSetting settings) async {
    await _prefs.setInt(AppConstants.prefThemeMode, settings.themeMode.dbValue);
    await _prefs.setBool(
      AppConstants.prefOnboardingDone,
      settings.onboardingDone,
    );
    final username = settings.username.trim();
    if (username.isEmpty) {
      await _prefs.remove(AppConstants.prefSignedInUser);
    } else {
      await _prefs.setString(AppConstants.prefSignedInUser, username);
    }
  }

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
    bool? habits,
    bool? blocks,
    bool? focus,
    String? time,
    String? taskTime,
    String? journalTime,
    String? moodTime,
    String? habitTime,
  }) => _dao.setReminders(
    tasks: tasks,
    journal: journal,
    mood: mood,
    habits: habits,
    blocks: blocks,
    focus: focus,
    time: time,
    taskTime: taskTime,
    journalTime: journalTime,
    moodTime: moodTime,
    habitTime: habitTime,
  );

  Future<void> setFocusPreferences({
    int? focusMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? longBreakEvery,
  }) => _dao.setFocusPreferences(
    focusMinutes: focusMinutes,
    shortBreakMinutes: shortBreakMinutes,
    longBreakMinutes: longBreakMinutes,
    longBreakEvery: longBreakEvery,
  );

  Future<void> resetStatistics() => _db.resetStatistics();

  /// Erases the database and every SharedPreferences value the app owns, so
  /// "reset everything" really returns to first launch (including theme and
  /// reminder markers, not just the database rows).
  Future<void> resetEverything() async {
    await _db.resetEverything();
    for (final key in [
      AppConstants.prefOnboardingDone,
      AppConstants.prefSignedInUser,
      AppConstants.prefCachedQuote,
      AppConstants.prefThemeMode,
      AppConstants.prefLastNotificationDate,
      AppConstants.prefStatResetAt,
    ]) {
      await _prefs.remove(key);
    }
    for (final category in ReminderCategory.values) {
      await _prefs.remove(AppConstants.reminderSentKey(category.name));
    }
  }
}

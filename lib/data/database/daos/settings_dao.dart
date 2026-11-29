import 'package:drift/drift.dart';

import '../app_database.dart';

import '../../../core/constants/enums.dart';
import '../tables.dart';

part 'settings_dao.g.dart';

@DriftAccessor(tables: [UserSettings])
class SettingsDao extends DatabaseAccessor<AppDatabase>
    with _$SettingsDaoMixin {
  SettingsDao(super.db);

  static const int singletonId = 1;

  Stream<UserSetting?> watchSettings() => (select(
    userSettings,
  )..where((s) => s.id.equals(singletonId))).watchSingleOrNull();

  Future<UserSetting?> getSettings() => (select(
    userSettings,
  )..where((s) => s.id.equals(singletonId))).getSingleOrNull();

  /// Creates the singleton row if it does not exist yet. Safe to call often.
  Future<UserSetting> ensureRow() async {
    final existing = await getSettings();
    if (existing != null) return existing;
    final now = DateTime.now();
    await into(userSettings).insertOnConflictUpdate(
      UserSettingsCompanion.insert(
        id: const Value(singletonId),
        createdAt: now,
        updatedAt: now,
      ),
    );
    return (await getSettings())!;
  }

  Future<void> saveProfile({
    required String username,
    required bool onboardingDone,
  }) async {
    final now = DateTime.now();
    await into(userSettings).insertOnConflictUpdate(
      UserSettingsCompanion.insert(
        id: const Value(singletonId),
        username: Value(username),
        onboardingDone: Value(onboardingDone),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> updateSettings(UserSettingsCompanion changes) async {
    await ensureRow();
    await (update(
      userSettings,
    )..where((s) => s.id.equals(singletonId))).write(changes);
  }

  Future<void> setTheme(ThemePreference preference) =>
      updateSettings(UserSettingsCompanion(themeMode: Value(preference)));

  Future<void> setUsername(String username) =>
      updateSettings(UserSettingsCompanion(username: Value(username)));

  Future<void> setOnboardingDone(bool done) =>
      updateSettings(UserSettingsCompanion(onboardingDone: Value(done)));

  Future<void> setReminders({
    bool? tasks,
    bool? journal,
    bool? mood,
    String? time,
  }) => updateSettings(
    UserSettingsCompanion(
      taskReminders: tasks == null ? const Value.absent() : Value(tasks),
      journalReminder: journal == null ? const Value.absent() : Value(journal),
      moodReminder: mood == null ? const Value.absent() : Value(mood),
      reminderTime: time == null ? const Value.absent() : Value(time),
    ),
  );

  /// Focus lengths are stored with the rest of the preferences so they survive
  /// a reinstall of the UI state and are available to the background isolate.
  Future<void> setFocusPreferences({
    int? focusMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? longBreakEvery,
  }) => updateSettings(
    UserSettingsCompanion(
      focusMinutes: focusMinutes == null
          ? const Value.absent()
          : Value(focusMinutes),
      shortBreakMinutes: shortBreakMinutes == null
          ? const Value.absent()
          : Value(shortBreakMinutes),
      longBreakMinutes: longBreakMinutes == null
          ? const Value.absent()
          : Value(longBreakMinutes),
      longBreakEvery: longBreakEvery == null
          ? const Value.absent()
          : Value(longBreakEvery),
    ),
  );
}

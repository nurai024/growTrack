import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../core/constants/enums.dart';
import 'daos/achievement_dao.dart';
import 'daos/goal_dao.dart';
import 'daos/journal_dao.dart';
import 'daos/mood_dao.dart';
import 'daos/productivity_dao.dart';
import 'daos/settings_dao.dart';
import 'daos/task_dao.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// GrowTrack's local relational database.
///
/// Eight tables with real relations (goal progress cascades from daily goals),
/// unique date constraints, and reactive `watch()` queries consumed by the UI.
@DriftDatabase(
  tables: [
    Tasks,
    ProductivityRecords,
    MoodRecords,
    JournalEntries,
    DailyGoals,
    GoalProgress,
    Achievements,
    UserSettings,
  ],
  daos: [
    TaskDao,
    ProductivityDao,
    MoodDao,
    JournalDao,
    GoalDao,
    AchievementDao,
    SettingsDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'growtrack'));

  /// In-memory instance used by unit tests.
  factory AppDatabase.forTesting(QueryExecutor executor) =>
      AppDatabase(executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _enableForeignKeys();
          await achievementDao.seedDefaults();
          await settingsDao.ensureRow();
        },
        onUpgrade: (m, from, to) async {
          // Version 2 added the reminder time column to user_settings.
          if (from < 2) {
            await m.addColumn(userSettings, userSettings.reminderTime);
          }
        },
        beforeOpen: (details) async {
          await _enableForeignKeys();
          if (details.wasCreated) return;
          await achievementDao.seedDefaults();
          await settingsDao.ensureRow();
        },
      );

  Future<void> _enableForeignKeys() =>
      customStatement('PRAGMA foreign_keys = ON;');

  /// Deletes all tracked statistics but keeps profile and settings.
  Future<void> resetStatistics() => transaction(() async {
        await taskDao.delete(tasks).go();
        await productivityDao.clearAll();
        await moodDao.clearAll();
        await journalDao.clearAll();
        await goalDao.clearAll();
        await achievementDao.resetUnlocks();
      });

  Future<void> resetEverything() async {
    await resetStatistics();
    await (delete(userSettings)..where((s) => s.id.equals(1))).go();
    await settingsDao.ensureRow();
  }
}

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
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _enableForeignKeys();
      await _createIndexes();
      await achievementDao.seedDefaults();
      await settingsDao.ensureRow();
    },
    onUpgrade: (m, from, to) async {
      // Version 2 added the reminder time column to user_settings.
      if (from < 2) {
        await m.addColumn(userSettings, userSettings.reminderTime);
      }
      // Version 3 added goal-progress session identity plus query indexes.
      // Existing progress rows keep a null session key and remain part of
      // their goal total; the unique index only covers keyed sessions, so it
      // cannot reject any pre-existing data.
      if (from < 3) {
        await m.addColumn(goalProgress, goalProgress.sessionKey);
      }
      await _createIndexes();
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

  /// Indexes used by list, calendar, search and analytics queries. They are
  /// created with `IF NOT EXISTS` so both fresh installs and upgrades can call
  /// this safely.
  Future<void> _createIndexes() async {
    const statements = [
      'CREATE INDEX IF NOT EXISTS idx_tasks_due_date '
          'ON tasks(due_date)',
      'CREATE INDEX IF NOT EXISTS idx_tasks_is_completed '
          'ON tasks(is_completed)',
      'CREATE INDEX IF NOT EXISTS idx_tasks_completed_at '
          'ON tasks(completed_at)',
      'CREATE INDEX IF NOT EXISTS idx_goal_progress_goal '
          'ON goal_progress(goal_id)',
      'CREATE INDEX IF NOT EXISTS idx_goal_progress_date '
          'ON goal_progress(date)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_goal_progress_session '
          'ON goal_progress(goal_id, session_key) '
          'WHERE session_key IS NOT NULL',
      'CREATE INDEX IF NOT EXISTS idx_mood_records_date '
          'ON mood_records(date)',
      'CREATE INDEX IF NOT EXISTS idx_journal_entries_date '
          'ON journal_entries(date)',
    ];
    for (final statement in statements) {
      await customStatement(statement);
    }
  }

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

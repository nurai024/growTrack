import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../core/constants/enums.dart';
import 'daos/achievement_dao.dart';
import 'daos/focus_dao.dart';
import 'daos/goal_dao.dart';
import 'daos/habit_dao.dart';
import 'daos/journal_dao.dart';
import 'daos/long_term_goal_dao.dart';
import 'daos/mood_dao.dart';
import 'daos/weekly_reflection_dao.dart';
import 'daos/productivity_dao.dart';
import 'daos/schedule_dao.dart';
import 'daos/search_dao.dart';
import 'daos/settings_dao.dart';
import 'daos/task_dao.dart';
import 'daos/trash_dao.dart';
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
    ScheduleBlocks,
    FocusSessions,
    Habits,
    HabitEntries,
    HabitSkips,
    LongTermGoals,
    Milestones,
    WeeklyReflections,
  ],
  daos: [
    TaskDao,
    ProductivityDao,
    MoodDao,
    JournalDao,
    GoalDao,
    AchievementDao,
    SettingsDao,
    ScheduleDao,
    FocusDao,
    HabitDao,
    LongTermGoalDao,
    WeeklyReflectionDao,
    SearchDao,
    TrashDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'growtrack'));

  /// In-memory instance used by unit tests.
  factory AppDatabase.forTesting(QueryExecutor executor) =>
      AppDatabase(executor);

  /// Current on-disk schema. Backups record this so an older build can refuse
  /// a file whose rows it cannot interpret.
  static const int currentSchemaVersion = 8;

  @override
  int get schemaVersion => currentSchemaVersion;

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
      // Version 4 adds subtasks, recurrence, the planner and persistent focus
      // sessions. Every new task column is nullable or has a default, so
      // existing rows keep their values and are never rewritten.
      if (from < 4) {
        await m.addColumn(tasks, tasks.parentTaskId);
        await m.addColumn(tasks, tasks.sortOrder);
        await m.addColumn(tasks, tasks.estimatedMinutes);
        await m.addColumn(tasks, tasks.recurrenceKind);
        await m.addColumn(tasks, tasks.recurrenceInterval);
        await m.addColumn(tasks, tasks.recurrenceWeekdays);
        await m.addColumn(tasks, tasks.recurrenceEndDate);
        await m.addColumn(tasks, tasks.recurrenceMode);
        await m.addColumn(tasks, tasks.recurrenceSourceId);
        await m.addColumn(tasks, tasks.recurrenceAnchorDate);
        await m.addColumn(tasks, tasks.isRecurrenceOverride);
        await m.addColumn(tasks, tasks.isSkipped);
        await m.addColumn(tasks, tasks.deletedAt);
        await m.addColumn(userSettings, userSettings.focusMinutes);
        await m.addColumn(userSettings, userSettings.shortBreakMinutes);
        await m.addColumn(userSettings, userSettings.longBreakMinutes);
        await m.addColumn(userSettings, userSettings.longBreakEvery);
        await m.createTable(scheduleBlocks);
        await m.createTable(focusSessions);
      }
      // Version 5 adds habits, long-term goals and per-category notification
      // schedules. New columns are additive; the previous single reminder time
      // is copied into the new category times so the user's choice survives.
      if (from < 5) {
        await m.addColumn(tasks, tasks.reminderMinutes);
        await m.addColumn(userSettings, userSettings.habitReminders);
        await m.addColumn(userSettings, userSettings.blockReminders);
        await m.addColumn(userSettings, userSettings.focusNotifications);
        await m.addColumn(userSettings, userSettings.taskReminderTime);
        await m.addColumn(userSettings, userSettings.journalReminderTime);
        await m.addColumn(userSettings, userSettings.moodReminderTime);
        await m.addColumn(userSettings, userSettings.habitReminderTime);
        await m.createTable(habits);
        await m.createTable(habitEntries);
        await m.createTable(habitSkips);
        await m.createTable(longTermGoals);
        await m.createTable(milestones);
        await customStatement(
          'UPDATE user_settings SET '
          'task_reminder_time = reminder_time, '
          'journal_reminder_time = reminder_time, '
          'mood_reminder_time = reminder_time, '
          'habit_reminder_time = reminder_time',
        );
      }
      // Version 6 enhances journal entries for Stage 4 reflections and adds a
      // dedicated weekly reflection table. All additions are additive.
      if (from < 6) {
        await m.addColumn(journalEntries, journalEntries.gratitude);
        await m.addColumn(journalEntries, journalEntries.dailyLearning);
        await m.addColumn(journalEntries, journalEntries.energyLevel);
        await m.addColumn(journalEntries, journalEntries.guidedReflection);
        await m.createTable(weeklyReflections);
      }
      // Version 7 lets achievements measure study, reading, focus, habit and
      // journal activity. Older badges default to the productive-day metric,
      // which is exactly what they already measured.
      if (from < 7) {
        await m.addColumn(achievements, achievements.metric);
      }
      // Version 8 gives journals, long-term goals and milestones a soft-delete
      // timestamp so Stage 5 can offer Recently Deleted with a 30-day window.
      // Existing rows are live data, so the new column starts null.
      if (from < 8) {
        // `journal_entries` has existed since v1, so every upgrade needs the
        // new column.
        await m.addColumn(journalEntries, journalEntries.deletedAt);
        // `long_term_goals` and `milestones` are created by the v5 migration
        // using the current table definition, which already includes the new
        // column. Only databases that already had them (v5 and later) need the
        // additive column, otherwise the upgrade fails on a duplicate name.
        if (from >= 5) {
          await m.addColumn(longTermGoals, longTermGoals.deletedAt);
          await m.addColumn(milestones, milestones.deletedAt);
        }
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
      'CREATE INDEX IF NOT EXISTS idx_tasks_parent '
          'ON tasks(parent_task_id)',
      'CREATE INDEX IF NOT EXISTS idx_tasks_deleted '
          'ON tasks(deleted_at)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_tasks_recurrence '
          'ON tasks(recurrence_source_id, due_date) '
          'WHERE recurrence_source_id IS NOT NULL AND due_date IS NOT NULL',
      'CREATE INDEX IF NOT EXISTS idx_schedule_blocks_date '
          'ON schedule_blocks(date)',
      'CREATE INDEX IF NOT EXISTS idx_schedule_blocks_task '
          'ON schedule_blocks(task_id)',
      'CREATE INDEX IF NOT EXISTS idx_focus_sessions_status '
          'ON focus_sessions(status)',
      'CREATE INDEX IF NOT EXISTS idx_focus_sessions_started '
          'ON focus_sessions(started_at)',
      'CREATE INDEX IF NOT EXISTS idx_habit_entries_date '
          'ON habit_entries(date)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_habit_entries_habit_date '
          'ON habit_entries(habit_id, date)',
      'CREATE INDEX IF NOT EXISTS idx_habits_deleted '
          'ON habits(deleted_at)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_habit_skips_habit_date '
          'ON habit_skips(habit_id, date)',
      'CREATE INDEX IF NOT EXISTS idx_milestones_goal '
          'ON milestones(goal_id)',
      'CREATE INDEX IF NOT EXISTS idx_long_term_goals_category '
          'ON long_term_goals(category)',
      'CREATE INDEX IF NOT EXISTS idx_long_term_goals_status '
          'ON long_term_goals(completed_at, archived_at)',
      'CREATE INDEX IF NOT EXISTS idx_journal_entries_deleted '
          'ON journal_entries(deleted_at)',
      'CREATE INDEX IF NOT EXISTS idx_long_term_goals_deleted '
          'ON long_term_goals(deleted_at)',
      'CREATE INDEX IF NOT EXISTS idx_milestones_deleted '
          'ON milestones(deleted_at)',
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
    await scheduleDao.clearAll();
    await focusDao.clearAll();
    await habitDao.clearAll();
    await longTermGoalDao.clearAll();
    await weeklyReflectionDao.clearAll();
    await achievementDao.resetUnlocks();
  });

  Future<void> resetEverything() async {
    await resetStatistics();
    await (delete(userSettings)..where((s) => s.id.equals(1))).go();
    await settingsDao.ensureRow();
  }
}

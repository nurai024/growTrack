import 'package:drift/native.dart';

import 'schema_v4.dart';
import 'schema_v5.dart';
import 'schema_v7.dart';

/// Creates an in-memory database with the schema and rows of an older app
/// version, so migration tests exercise the real `onUpgrade` path instead of a
/// freshly created database.
///
/// Version history:
/// * v1 - original eight tables.
/// * v2 - adds `user_settings.reminder_time`.
/// * v3 - adds `goal_progress.session_key` and query indexes.
/// * v4 - adds recurrence/subtasks/soft delete, planner blocks, focus sessions
///   and focus preferences.
/// * v5 - adds habits, long-term goals/milestones and per-category reminders.
/// * v7 - adds Stage 4 reflection columns and achievement metrics.
///
/// v3 is described inline while v4, v5 and v7 are captured verbatim in
/// `schema_v4.dart`, `schema_v5.dart` and `schema_v7.dart`, so future schema
/// changes are always tested against the exact SQL that shipped. Keeping v5
/// and v7 is deliberate: v5 guards the Stage 4 upgrade and v7 is the last
/// schema before Stage 5's soft-delete columns.
abstract final class LegacyDatabase {
  static const int taskId = 1;
  static const int goalId = 1;

  static DateTime get seededDay => DateTime(2026, 11, 20);

  static int _epoch(DateTime value) => value.millisecondsSinceEpoch ~/ 1000;

  static NativeDatabase create({required int version}) {
    assert(
      version == 7 || (version >= 1 && version <= 5),
      'Only shipped schemas are offered',
    );
    return NativeDatabase.memory(
      setup: (db) {
        if (version == 7) {
          for (final statement in schemaV7) {
            db.execute(statement);
          }
        } else if (version == 5) {
          for (final statement in schemaV5) {
            db.execute(statement);
          }
        } else if (version == 4) {
          for (final statement in schemaV4) {
            db.execute(statement);
          }
        } else {
          for (final statement in _schema(version)) {
            db.execute(statement);
          }
          if (version >= 3) {
            for (final statement in _v3Indexes) {
              db.execute(statement);
            }
          }
        }
        for (final statement in _seed(version)) {
          db.execute(statement);
        }
        db.execute('PRAGMA user_version = $version;');
      },
    );
  }

  static const List<String> _v3Indexes = [
    'CREATE INDEX IF NOT EXISTS idx_tasks_due_date ON tasks(due_date)',
    'CREATE INDEX IF NOT EXISTS idx_tasks_is_completed ON tasks(is_completed)',
    'CREATE INDEX IF NOT EXISTS idx_tasks_completed_at ON tasks(completed_at)',
    'CREATE INDEX IF NOT EXISTS idx_goal_progress_goal '
        'ON goal_progress(goal_id)',
    'CREATE INDEX IF NOT EXISTS idx_goal_progress_date '
        'ON goal_progress(date)',
    'CREATE UNIQUE INDEX IF NOT EXISTS idx_goal_progress_session '
        'ON goal_progress(goal_id, session_key) '
        'WHERE session_key IS NOT NULL',
    'CREATE INDEX IF NOT EXISTS idx_mood_records_date ON mood_records(date)',
    'CREATE INDEX IF NOT EXISTS idx_journal_entries_date '
        'ON journal_entries(date)',
  ];

  static List<String> _schema(int version) => [
    '''
    CREATE TABLE tasks (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      notes TEXT NOT NULL DEFAULT '',
      category INTEGER NOT NULL,
      priority INTEGER NOT NULL,
      due_date INTEGER NULL,
      is_completed INTEGER NOT NULL DEFAULT 0,
      completed_at INTEGER NULL,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE productivity_records (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      date INTEGER NOT NULL,
      useful_hours REAL NOT NULL,
      unproductive_hours REAL NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL,
      UNIQUE (date)
    )
    ''',
    '''
    CREATE TABLE mood_records (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      date INTEGER NOT NULL,
      mood INTEGER NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL,
      UNIQUE (date)
    )
    ''',
    '''
    CREATE TABLE journal_entries (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      date INTEGER NOT NULL,
      best_moment TEXT NOT NULL DEFAULT '',
      learned TEXT NOT NULL DEFAULT '',
      thoughts TEXT NOT NULL DEFAULT '',
      reflection TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      UNIQUE (date)
    )
    ''',
    '''
    CREATE TABLE daily_goals (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      date INTEGER NOT NULL,
      type INTEGER NOT NULL,
      target_hours REAL NOT NULL,
      created_at INTEGER NOT NULL,
      UNIQUE (date, type)
    )
    ''',
    '''
    CREATE TABLE goal_progress (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      goal_id INTEGER NOT NULL REFERENCES daily_goals (id) ON DELETE CASCADE,
      date INTEGER NOT NULL,
      achieved_hours REAL NOT NULL,
      ${version >= 3 ? 'session_key TEXT NULL,' : ''}
      created_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE achievements (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      code TEXT NOT NULL,
      title TEXT NOT NULL,
      description TEXT NOT NULL,
      threshold_days INTEGER NOT NULL,
      unlocked_at INTEGER NULL,
      UNIQUE (code)
    )
    ''',
    '''
    CREATE TABLE user_settings (
      id INTEGER NOT NULL PRIMARY KEY,
      username TEXT NOT NULL DEFAULT '',
      onboarding_done INTEGER NOT NULL DEFAULT 0,
      theme_mode INTEGER NOT NULL DEFAULT 2,
      task_reminders INTEGER NOT NULL DEFAULT 1,
      journal_reminder INTEGER NOT NULL DEFAULT 1,
      mood_reminder INTEGER NOT NULL DEFAULT 1,
      ${version >= 2 ? "reminder_time TEXT NOT NULL DEFAULT '20:00'," : ''}
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )
    ''',
  ];

  static List<String> _seed(int version) {
    final now = _epoch(DateTime(2026, 11, 20, 9));
    final day = _epoch(seededDay);
    return [
      "INSERT INTO tasks (id, title, notes, category, priority, due_date, "
          "is_completed, completed_at, created_at, updated_at) VALUES "
          "($taskId, 'Legacy task', 'kept notes', 0, 1, $day, 0, NULL, $now, $now)",
      "INSERT INTO productivity_records (date, useful_hours, "
          "unproductive_hours, note, created_at) VALUES ($day, 5.0, 1.0, "
          "'Preserved', $now)",
      "INSERT INTO mood_records (date, mood, note, created_at) VALUES "
          "($day, 3, 'calm', $now)",
      "INSERT INTO journal_entries (date, best_moment, learned, thoughts, "
          "reflection, created_at, updated_at) VALUES ($day, 'Kept entry', "
          "'migration', 'still here', 'grateful', $now, $now)",
      "INSERT INTO daily_goals (id, date, type, target_hours, created_at) "
          "VALUES ($goalId, $day, 0, 2.0, $now)",
      "INSERT INTO goal_progress (goal_id, date, achieved_hours, created_at) "
          "VALUES ($goalId, $day, 0.5, $now)",
      "INSERT INTO goal_progress (goal_id, date, achieved_hours, created_at) "
          "VALUES ($goalId, $day, 1.0, $now)",
      "INSERT INTO user_settings (id, username, onboarding_done, theme_mode, "
          "task_reminders, journal_reminder, mood_reminder, "
          "${version >= 2 ? 'reminder_time, ' : ''}created_at, updated_at) "
          "VALUES (1, 'Legacy Anna', 1, 0, 1, 1, 0, "
          "${version >= 2 ? "'07:30', " : ''}$now, $now)",
      if (version >= 4) ..._v4Seed(now: now, day: day),
      if (version >= 5) ..._v5Seed(now: now, day: day),
    ];
  }

  /// Rows that only schema v5 can store: a habit with a completed day, a
  /// long-term goal with a milestone, and the three achievement rows Stage 3
  /// shipped. They prove the Stage 4 migration keeps habit, goal and badge
  /// data intact.
  static List<String> _v5Seed({required int now, required int day}) {
    return [
      "INSERT INTO habits (id, title, schedule_kind, weekdays, kind, "
          "target_value, start_date, created_at, updated_at) VALUES "
          "(1, 'Read 20 pages', 0, 127, 0, 1.0, $day, $now, $now)",
      "INSERT INTO habit_entries (habit_id, date, value, created_at, "
          "updated_at) VALUES (1, $day, 1.0, $now, $now)",
      "INSERT INTO long_term_goals (id, title, category, target_value, "
          "progress_source, manual_progress, created_at, updated_at) "
          "VALUES (1, 'Read 12 books', 5, 12.0, 0, 4.0, $now, $now)",
      "INSERT INTO milestones (goal_id, title, is_completed, sort_order, "
          "created_at, updated_at) VALUES (1, 'First book', 1, 0, $now, $now)",
      "INSERT INTO achievements (code, title, description, threshold_days) "
          "VALUES ('streak_3', 'First Steps', '3 productive days', 3)",
      "INSERT INTO achievements (code, title, description, threshold_days) "
          "VALUES ('streak_7', 'One Week Strong', '7 productive days', 7)",
      "INSERT INTO achievements (code, title, description, threshold_days) "
          "VALUES ('streak_30', 'Growth Master', '30 productive days', 30)",
      // Distinct per-category times prove v5 settings survive v6 and v7.
      "UPDATE user_settings SET task_reminder_time = '06:15', "
          "journal_reminder_time = '21:30', mood_reminder_time = '22:45', "
          "habit_reminder_time = '07:05' WHERE id = 1",
    ];
  }

  /// Rows that only schema v4 can store: a recurrence series with a generated
  /// occurrence, a planner block and a completed focus session. They prove v5
  /// migrations preserve Stage 2 data instead of dropping it.
  static List<String> _v4Seed({required int now, required int day}) {
    final tomorrow = _epoch(
      DateTime(2026, 11, 21).add(const Duration(hours: 9)),
    );
    return [
      "INSERT INTO tasks (id, title, notes, category, priority, due_date, "
          "is_completed, completed_at, recurrence_kind, recurrence_anchor_date, "
          "recurrence_weekdays, created_at, updated_at) VALUES "
          "(2, 'Weekly review', '', 1, 1, $day, 0, NULL, 2, $day, 32, $now, $now)",
      "INSERT INTO tasks (id, title, notes, category, priority, due_date, "
          "is_completed, completed_at, recurrence_source_id, created_at, "
          "updated_at) VALUES (3, 'Weekly review', '', 1, 1, $tomorrow, 0, "
          "NULL, 2, $now, $now)",
      "INSERT INTO schedule_blocks (date, start_minute, end_minute, title, "
          "kind, task_id, note, reminder_minutes, created_at, updated_at) "
          "VALUES ($day, 480, 510, 'Deep work', 1, 2, 'kept block', 10, "
          "$now, $now)",
      "INSERT INTO focus_sessions (task_id, phase, status, planned_seconds, "
          "elapsed_seconds, started_at, ended_at, interruptions, created_at, "
          "updated_at) VALUES (2, 0, 2, 1500, 1500, $day, $day, 1, $now, $now)",
    ];
  }
}

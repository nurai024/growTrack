import 'package:drift/native.dart';

/// Creates an in-memory database with the schema and rows of an older app
/// version, so migration tests exercise the real `onUpgrade` path instead of a
/// freshly created database.
///
/// Version history:
/// * v1 - original eight tables.
/// * v2 - adds `user_settings.reminder_time`.
/// * v3 - adds `goal_progress.session_key` and query indexes.
abstract final class LegacyDatabase {
  static const int taskId = 1;
  static const int goalId = 1;

  static DateTime get seededDay => DateTime(2026, 11, 20);

  static int _epoch(DateTime value) => value.millisecondsSinceEpoch ~/ 1000;

  static NativeDatabase create({required int version}) {
    assert(version == 1 || version == 2, 'Only shipped schemas are offered');
    return NativeDatabase.memory(
      setup: (db) {
        for (final statement in _schema(version)) {
          db.execute(statement);
        }
        for (final statement in _seed(version)) {
          db.execute(statement);
        }
        db.execute('PRAGMA user_version = $version;');
      },
    );
  }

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
    ];
  }
}

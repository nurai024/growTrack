import '../../domain/growth.dart';
import '../database/app_database.dart';

/// Reads the user's real history for the Personal Growth Timeline.
///
/// The query is a single read-only union over the tables that already store
/// completion dates. It adds no schema, no demo rows and no derived statistics
/// table; every timeline entry is a row the user actually created.
class GrowthRepository {
  GrowthRepository(this._database);

  static const int maxEvents = 400;

  final AppDatabase _database;

  Future<GrowthTimeline> load() async {
    final rows = await _database.customSelect(_timelineSql).get();
    final events = <GrowthEvent>[];
    for (final row in rows) {
      final seconds = row.readNullable<int>('happened_at');
      if (seconds == null) continue;
      final kind = GrowthEventKind.fromKey(row.read<String>('kind'));
      final rawValue = row.readNullable<double>('raw_value');
      events.add(
        GrowthEvent(
          kind: kind,
          title: row.read<String>('title').trim(),
          detail: (row.readNullable<String>('detail') ?? '').trim(),
          date: DateTime.fromMillisecondsSinceEpoch(seconds * 1000),
          value: rawValue,
        ),
      );
    }
    events.sort((a, b) => b.date.compareTo(a.date));
    return GrowthTimeline(events: events);
  }

  static const String _timelineSql =
      '''
    SELECT 'task' AS kind,
           title AS title,
           substr(notes, 1, 120) AS detail,
           completed_at AS happened_at,
           NULL AS raw_value
      FROM tasks
     WHERE completed_at IS NOT NULL AND deleted_at IS NULL
    UNION ALL
    SELECT 'journal',
           CASE WHEN trim(best_moment) = '' THEN 'Journal entry'
                ELSE best_moment END,
           COALESCE(
             NULLIF(gratitude, ''),
             NULLIF(learned, ''),
             NULLIF(thoughts, ''),
             NULLIF(reflection, ''),
             NULLIF(daily_learning, ''),
             ''
           ),
           date,
           NULL
      FROM journal_entries
     WHERE deleted_at IS NULL
    UNION ALL
    SELECT 'habit',
           habits.title,
           CASE WHEN trim(habit_entries.note) = '' THEN 'Habit completed'
                ELSE habit_entries.note END,
           habit_entries.date,
           habit_entries.value
      FROM habit_entries
      JOIN habits ON habits.id = habit_entries.habit_id
     WHERE habits.deleted_at IS NULL
    UNION ALL
    SELECT 'goal',
           title,
           'Long-term goal completed',
           completed_at,
           NULL
      FROM long_term_goals
     WHERE completed_at IS NOT NULL AND deleted_at IS NULL
    UNION ALL
    SELECT 'milestone',
           milestones.title,
           'Milestone reached',
           milestones.completed_at,
           NULL
      FROM milestones
     WHERE milestones.completed_at IS NOT NULL AND deleted_at IS NULL
    UNION ALL
    SELECT 'focus',
           'Focus session',
           CAST(MAX(elapsed_seconds, 0) / 60 AS TEXT) || ' min focused',
           ended_at,
           CAST(elapsed_seconds AS REAL)
      FROM focus_sessions
     WHERE status = 2 AND ended_at IS NOT NULL
    UNION ALL
    SELECT 'achievement',
           title,
           description,
           unlocked_at,
           NULL
      FROM achievements
     WHERE unlocked_at IS NOT NULL
     ORDER BY happened_at DESC
     LIMIT $maxEvents
  ''';
}

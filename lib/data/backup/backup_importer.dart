import 'package:drift/drift.dart';

import '../database/app_database.dart';
import 'backup_document.dart';

enum ImportMode {
  /// Adds records from the backup and keeps everything already on the device.
  /// Primary keys are regenerated and relationships remapped, so existing
  /// rows are never overwritten.
  merge,

  /// Clears all app data and installs the backup exactly as recorded. A safety
  /// backup of the current data is taken by the caller first.
  replace,
}

class ImportSummary {
  const ImportSummary({
    required this.mode,
    this.inserted = 0,
    this.skipped = 0,
    this.updated = 0,
    this.warnings = const [],
    this.safetyBackupPath,
  });

  final ImportMode mode;
  final int inserted;
  final int skipped;
  final int updated;
  final List<String> warnings;
  final String? safetyBackupPath;

  int get processed => inserted + skipped + updated;

  ImportSummary withSafetyBackup(String? path) => ImportSummary(
    mode: mode,
    inserted: inserted,
    skipped: skipped,
    updated: updated,
    warnings: warnings,
    safetyBackupPath: path,
  );
}

/// Applies a validated [BackupDocument] in one transaction. A malformed row or
/// a constraint failure rolls the whole import back, so the database is never
/// left half restored.
class BackupImporter {
  BackupImporter(this._db);

  final AppDatabase _db;

  Future<ImportSummary> apply(
    BackupDocument document, {
    required ImportMode mode,
  }) async {
    final builder = _SummaryBuilder(mode);
    await _db.transaction(() async {
      if (mode == ImportMode.replace) {
        await _clearAll();
        await _insertReplace(document, builder);
      } else {
        await _insertMerge(document, builder);
      }
      // Restored files may predate newly seeded badges, and a replace import
      // clears the settings row, so restore both invariants.
      await _db.achievementDao.seedDefaults();
      await _db.settingsDao.ensureRow();
    });
    return builder.build();
  }

  Future<void> _clearAll() async {
    // Children before parents. The order also keeps cascades from racing each
    // other when foreign keys are enabled.
    const tables = [
      'goal_progress',
      'schedule_blocks',
      'focus_sessions',
      'habit_entries',
      'habit_skips',
      'milestones',
      'tasks',
      'daily_goals',
      'long_term_goals',
      'habits',
      'journal_entries',
      'mood_records',
      'productivity_records',
      'weekly_reflections',
      'achievements',
      'user_settings',
    ];
    for (final table in tables) {
      await _db.customStatement('DELETE FROM $table');
    }
  }

  // --- Replace --------------------------------------------------------------

  Future<void> _insertReplace(
    BackupDocument document,
    _SummaryBuilder summary,
  ) async {
    final habits = _parse(document, 'habits', Habit.fromJson);
    for (final habit in habits) {
      await _db.into(_db.habits).insert(habit.toCompanion(true));
      summary.inserted++;
    }

    // Habit history keeps the original habit IDs, which replace preserves.
    final habitEntries = _parse(
      document,
      'habit_entries',
      HabitEntry.fromJson,
    );
    for (final entry in habitEntries) {
      await _db.into(_db.habitEntries).insert(entry.toCompanion(true));
      summary.inserted++;
    }

    final habitSkips = _parse(document, 'habit_skips', HabitSkip.fromJson);
    for (final skip in habitSkips) {
      await _db.into(_db.habitSkips).insert(skip.toCompanion(true));
      summary.inserted++;
    }

    final goals = _parse(
      document,
      'long_term_goals',
      LongTermGoal.fromJson,
    );
    for (final goal in goals) {
      await _db.into(_db.longTermGoals).insert(goal.toCompanion(true));
      summary.inserted++;
    }

    final milestones = _parse(document, 'milestones', Milestone.fromJson);
    for (final milestone in milestones) {
      await _db.into(_db.milestones).insert(milestone.toCompanion(true));
      summary.inserted++;
    }

    final tasks = _parse(document, 'tasks', Task.fromJson);
    for (final task in tasks) {
      // Insert the self-references later so a child can precede its parent
      // without tripping the immediate foreign key check.
      await _db.into(_db.tasks).insert(
        task.toCompanion(true).copyWith(
          parentTaskId: const Value(null),
          recurrenceSourceId: const Value(null),
        ),
      );
      summary.inserted++;
    }
    for (final task in tasks) {
      if (task.parentTaskId == null && task.recurrenceSourceId == null) {
        continue;
      }
      await (_db.update(
        _db.tasks,
      )..where((t) => t.id.equals(task.id))).write(
        TasksCompanion(
          parentTaskId: Value(task.parentTaskId),
          recurrenceSourceId: Value(task.recurrenceSourceId),
        ),
      );
    }

    final blocks = _parse(document, 'schedule_blocks', ScheduleBlock.fromJson);
    for (final block in blocks) {
      await _db.into(_db.scheduleBlocks).insert(block.toCompanion(true));
      summary.inserted++;
    }

    final focus = _parse(document, 'focus_sessions', FocusSession.fromJson);
    for (final session in focus) {
      await _db.into(_db.focusSessions).insert(session.toCompanion(true));
      summary.inserted++;
    }

    final goalsToday = _parse(document, 'daily_goals', DailyGoal.fromJson);
    for (final goal in goalsToday) {
      await _db.into(_db.dailyGoals).insert(goal.toCompanion(true));
      summary.inserted++;
    }

    final progress = _parse(document, 'goal_progress', GoalProgressEntry.fromJson);
    for (final entry in progress) {
      await _db.into(_db.goalProgress).insert(entry.toCompanion(true));
      summary.inserted++;
    }

    final journal = _parse(document, 'journal_entries', JournalEntry.fromJson);
    for (final entry in journal) {
      await _db.into(_db.journalEntries).insert(entry.toCompanion(true));
      summary.inserted++;
    }

    final moods = _parse(document, 'mood_records', MoodRecord.fromJson);
    for (final mood in moods) {
      await _db.into(_db.moodRecords).insert(mood.toCompanion(true));
      summary.inserted++;
    }

    final productivity = _parse(
      document,
      'productivity_records',
      ProductivityRecord.fromJson,
    );
    for (final record in productivity) {
      await _db.into(_db.productivityRecords).insert(record.toCompanion(true));
      summary.inserted++;
    }

    final weekly = _parse(
      document,
      'weekly_reflections',
      WeeklyReflection.fromJson,
    );
    for (final reflection in weekly) {
      await _db.into(_db.weeklyReflections).insert(
        reflection.toCompanion(true),
      );
      summary.inserted++;
    }

    final achievements = _parse(
      document,
      'achievements',
      Achievement.fromJson,
    );
    for (final achievement in achievements) {
      await _db.into(_db.achievements).insert(
        achievement.toCompanion(true),
      );
      summary.inserted++;
    }

    final settings = _parse(document, 'user_settings', UserSetting.fromJson);
    for (final setting in settings) {
      await _db.into(_db.userSettings).insert(setting.toCompanion(true));
      summary.inserted++;
    }
  }

  // --- Merge ----------------------------------------------------------------

  Future<void> _insertMerge(
    BackupDocument document,
    _SummaryBuilder summary,
  ) async {
    // Habits and their history.
    final habitIds = <int, int>{};
    for (final habit in _parse(document, 'habits', Habit.fromJson)) {
      final id = await _db
          .into(_db.habits)
          .insert(habit.toCompanion(true).copyWith(id: const Value.absent()));
      habitIds[habit.id] = id;
      summary.inserted++;
    }

    for (final entry in _parse(document, 'habit_entries', HabitEntry.fromJson)) {
      final habitId = habitIds[entry.habitId];
      if (habitId == null) {
        summary.skip('Habit entry without its habit');
        continue;
      }
      final exists = await (_db.select(_db.habitEntries)..where(
            (e) => e.habitId.equals(habitId) & e.date.equals(entry.date),
          ))
          .getSingleOrNull();
      if (exists != null) {
        summary.skipped++;
        continue;
      }
      await _db.into(_db.habitEntries).insert(
        entry.toCompanion(true).copyWith(
          id: const Value.absent(),
          habitId: Value(habitId),
        ),
      );
      summary.inserted++;
    }

    for (final skip in _parse(document, 'habit_skips', HabitSkip.fromJson)) {
      final habitId = habitIds[skip.habitId];
      if (habitId == null) {
        summary.skip('Rest day without its habit');
        continue;
      }
      final exists = await (_db.select(_db.habitSkips)..where(
            (s) => s.habitId.equals(habitId) & s.date.equals(skip.date),
          ))
          .getSingleOrNull();
      if (exists != null) {
        summary.skipped++;
        continue;
      }
      await _db.into(_db.habitSkips).insert(
        skip.toCompanion(true).copyWith(
          id: const Value.absent(),
          habitId: Value(habitId),
        ),
      );
      summary.inserted++;
    }

    // Long-term goals and milestones.
    final goalIds = <int, int>{};
    for (final goal in _parse(document, 'long_term_goals', LongTermGoal.fromJson)) {
      final linked = goal.linkedHabitId == null
          ? null
          : habitIds[goal.linkedHabitId!];
      final id = await _db
          .into(_db.longTermGoals)
          .insert(
            goal.toCompanion(true).copyWith(
              id: const Value.absent(),
              linkedHabitId: Value(linked),
            ),
          );
      goalIds[goal.id] = id;
      summary.inserted++;
    }

    for (final milestone in _parse(document, 'milestones', Milestone.fromJson)) {
      final goalId = goalIds[milestone.goalId];
      if (goalId == null) {
        summary.skip('Milestone without its goal');
        continue;
      }
      await _db.into(_db.milestones).insert(
        milestone.toCompanion(true).copyWith(
          id: const Value.absent(),
          goalId: Value(goalId),
        ),
      );
      summary.inserted++;
    }

    // Tasks: insert them detached, then rebuild parent and series links on the
    // new primary keys.
    final taskIds = <int, int>{};
    final importedTasks = <Task>[];
    for (final task in _parse(document, 'tasks', Task.fromJson)) {
      final id = await _db.into(_db.tasks).insert(
        task.toCompanion(true).copyWith(
          id: const Value.absent(),
          parentTaskId: const Value(null),
          recurrenceSourceId: const Value(null),
        ),
      );
      taskIds[task.id] = id;
      importedTasks.add(task);
      summary.inserted++;
    }
    for (final task in importedTasks) {
      final newId = taskIds[task.id]!;
      final parentId = task.parentTaskId == null
          ? null
          : taskIds[task.parentTaskId!];
      final sourceId = task.recurrenceSourceId == null
          ? null
          : taskIds[task.recurrenceSourceId!];
      if (task.parentTaskId != null && parentId == null) {
        summary.skip('Subtask ${task.title} kept as a standalone task');
      }
      await (_db.update(
        _db.tasks,
      )..where((t) => t.id.equals(newId))).write(
        TasksCompanion(
          parentTaskId: Value(parentId),
          recurrenceSourceId: Value(sourceId),
        ),
      );
    }

    for (final block in _parse(document, 'schedule_blocks', ScheduleBlock.fromJson)) {
      await _db.into(_db.scheduleBlocks).insert(
        block.toCompanion(true).copyWith(
          id: const Value.absent(),
          taskId: Value(
            block.taskId == null ? null : taskIds[block.taskId!],
          ),
        ),
      );
      summary.inserted++;
    }

    for (final session in _parse(document, 'focus_sessions', FocusSession.fromJson)) {
      await _db.into(_db.focusSessions).insert(
        session.toCompanion(true).copyWith(
          id: const Value.absent(),
          taskId: Value(
            session.taskId == null ? null : taskIds[session.taskId!],
          ),
        ),
      );
      summary.inserted++;
    }

    // Daily goals and their sessions, with the unique date/type key respected.
    final dailyGoalIds = <int, int>{};
    for (final goal in _parse(document, 'daily_goals', DailyGoal.fromJson)) {
      final exists = await (_db.select(_db.dailyGoals)..where(
            (g) => g.date.equals(goal.date) & g.type.equalsValue(goal.type),
          ))
          .getSingleOrNull();
      if (exists != null) {
        summary.skipped++;
        continue;
      }
      final id = await _db
          .into(_db.dailyGoals)
          .insert(goal.toCompanion(true).copyWith(id: const Value.absent()));
      dailyGoalIds[goal.id] = id;
      summary.inserted++;
    }

    for (final entry in _parse(document, 'goal_progress', GoalProgressEntry.fromJson)) {
      final goalId = dailyGoalIds[entry.goalId];
      if (goalId == null) {
        summary.skip('Progress session without its daily goal');
        continue;
      }
      if (entry.sessionKey != null) {
        final exists = await (_db.select(_db.goalProgress)..where(
              (p) =>
                  p.goalId.equals(goalId) &
                  p.sessionKey.equals(entry.sessionKey!),
            ))
            .getSingleOrNull();
        if (exists != null) {
          summary.skipped++;
          continue;
        }
      }
      await _db.into(_db.goalProgress).insert(
        entry.toCompanion(true).copyWith(
          id: const Value.absent(),
          goalId: Value(goalId),
        ),
      );
      summary.inserted++;
    }

    // Date-keyed records: the local record wins so a merge never overwrites
    // something the user already has.
    for (final entry in _parse(document, 'journal_entries', JournalEntry.fromJson)) {
      final exists = await (_db.select(_db.journalEntries)
            ..where((e) => e.date.equals(entry.date)))
          .getSingleOrNull();
      if (exists != null) {
        summary.skipped++;
        continue;
      }
      await _db.into(_db.journalEntries).insert(
        entry.toCompanion(true).copyWith(id: const Value.absent()),
      );
      summary.inserted++;
    }

    for (final mood in _parse(document, 'mood_records', MoodRecord.fromJson)) {
      final exists = await (_db.select(
        _db.moodRecords,
      )..where((m) => m.date.equals(mood.date))).getSingleOrNull();
      if (exists != null) {
        summary.skipped++;
        continue;
      }
      await _db.into(_db.moodRecords).insert(
        mood.toCompanion(true).copyWith(id: const Value.absent()),
      );
      summary.inserted++;
    }

    for (final record in _parse(
      document,
      'productivity_records',
      ProductivityRecord.fromJson,
    )) {
      final exists = await (_db.select(_db.productivityRecords)
            ..where((p) => p.date.equals(record.date)))
          .getSingleOrNull();
      if (exists != null) {
        summary.skipped++;
        continue;
      }
      await _db.into(_db.productivityRecords).insert(
        record.toCompanion(true).copyWith(id: const Value.absent()),
      );
      summary.inserted++;
    }

    for (final reflection in _parse(
      document,
      'weekly_reflections',
      WeeklyReflection.fromJson,
    )) {
      final exists = await (_db.select(_db.weeklyReflections)
            ..where((r) => r.weekStart.equals(reflection.weekStart)))
          .getSingleOrNull();
      if (exists != null) {
        summary.skipped++;
        continue;
      }
      await _db.into(_db.weeklyReflections).insert(
        reflection.toCompanion(true).copyWith(id: const Value.absent()),
      );
      summary.inserted++;
    }

    // Badges match by code. A backup can restore an unlock date the local row
    // has not recorded, but it never revokes an unlock.
    for (final achievement in _parse(
      document,
      'achievements',
      Achievement.fromJson,
    )) {
      final existing = await (_db.select(_db.achievements)
            ..where((a) => a.code.equals(achievement.code)))
          .getSingleOrNull();
      if (existing == null) {
        await _db.into(_db.achievements).insert(
          achievement.toCompanion(true).copyWith(id: const Value.absent()),
        );
        summary.inserted++;
      } else if (existing.unlockedAt == null &&
          achievement.unlockedAt != null) {
        await (_db.update(
          _db.achievements,
        )..where((a) => a.id.equals(existing.id))).write(
          AchievementsCompanion(unlockedAt: Value(achievement.unlockedAt)),
        );
        summary.updated++;
      } else {
        summary.skipped++;
      }
    }

    // Settings and profile stay local during a merge by design.
    summary.skipped += _rowCount(document, 'user_settings');
    summary.skip('Settings kept unchanged');
  }

  // --- Helpers --------------------------------------------------------------

  List<T> _parse<T>(
    BackupDocument document,
    String table,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final rows = document.data[table] ?? const [];
    final parsed = <T>[];
    for (var index = 0; index < rows.length; index++) {
      try {
        parsed.add(fromJson(rows[index]));
      } catch (error) {
        throw BackupValidationException(
          'Could not read row ${index + 1} in "$table": $error',
        );
      }
    }
    return parsed;
  }

  int _rowCount(BackupDocument document, String table) =>
      document.data[table]?.length ?? 0;
}

class _SummaryBuilder {
  _SummaryBuilder(this.mode);

  final ImportMode mode;
  int inserted = 0;
  int skipped = 0;
  int updated = 0;
  final List<String> warnings = [];

  void skip(String warning) {
    if (!warnings.contains(warning)) warnings.add(warning);
  }

  ImportSummary build() => ImportSummary(
    mode: mode,
    inserted: inserted,
    skipped: skipped,
    updated: updated,
    warnings: List.unmodifiable(warnings),
  );
}

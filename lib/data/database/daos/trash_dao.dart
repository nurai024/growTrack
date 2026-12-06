import 'package:drift/drift.dart';

import '../../../domain/trash.dart';
import '../app_database.dart';
import '../tables.dart';

part 'trash_dao.g.dart';

/// Recently Deleted queries and the 30-day retention sweep.
///
/// Tasks, habits, journals, goals and milestones all carry `deleted_at`; a
/// single row is shown for a deleted task tree because restoring the parent
/// restores its subtasks with it.
@DriftAccessor(
  tables: [Tasks, Habits, JournalEntries, LongTermGoals, Milestones],
)
class TrashDao extends DatabaseAccessor<AppDatabase> with _$TrashDaoMixin {
  TrashDao(super.db);

  Stream<List<TrashEntry>> watchTrash() async* {
    yield await loadTrash();
    final updates = db.tableUpdates(
      TableUpdateQuery.onAllTables([
        tasks,
        habits,
        journalEntries,
        longTermGoals,
        milestones,
      ]),
    );
    await for (final _ in updates) {
      yield await loadTrash();
    }
  }

  Future<List<TrashEntry>> loadTrash() async {
    final entries = <TrashEntry>[];

    final deletedTasks =
        await (select(tasks)..where(
              (t) => t.deletedAt.isNotNull() & t.parentTaskId.isNull(),
            ))
            .get();
    for (final task in deletedTasks) {
      final children =
          await (select(tasks)..where(
                (t) => t.parentTaskId.equals(task.id) & t.deletedAt.isNotNull(),
              ))
              .get();
      entries.add(
        TrashEntry(
          category: TrashCategory.task,
          id: task.id,
          title: task.title,
          subtitle: children.isEmpty
              ? 'Task'
              : 'Task with ${children.length} subtask${children.length == 1 ? '' : 's'}',
          deletedAt: task.deletedAt!,
        ),
      );
    }

    final deletedHabits =
        await (select(habits)..where((h) => h.deletedAt.isNotNull())).get();
    entries.addAll([
      for (final habit in deletedHabits)
        TrashEntry(
          category: TrashCategory.habit,
          id: habit.id,
          title: habit.title,
          subtitle: 'Habit',
          deletedAt: habit.deletedAt!,
        ),
    ]);

    final deletedJournals =
        await (select(journalEntries)..where(
              (e) => e.deletedAt.isNotNull(),
            ))
            .get();
    entries.addAll([
      for (final entry in deletedJournals)
        TrashEntry(
          category: TrashCategory.journal,
          id: entry.id,
          title: entry.bestMoment.trim().isEmpty
              ? 'Journal entry'
              : entry.bestMoment.trim(),
          subtitle:
              'Journal entry · ${entry.date.year}-${entry.date.month.toString().padLeft(2, '0')}-${entry.date.day.toString().padLeft(2, '0')}',
          deletedAt: entry.deletedAt!,
        ),
    ]);

    final deletedGoals =
        await (select(longTermGoals)..where(
              (g) => g.deletedAt.isNotNull(),
            ))
            .get();
    final deletedGoalIds = deletedGoals.map((goal) => goal.id).toSet();
    entries.addAll([
      for (final goal in deletedGoals)
        TrashEntry(
          category: TrashCategory.goal,
          id: goal.id,
          title: goal.title,
          subtitle: 'Long-term goal',
          deletedAt: goal.deletedAt!,
        ),
    ]);

    final deletedMilestones =
        await (select(milestones)..where(
              (m) => m.deletedAt.isNotNull(),
            ))
            .get();
    if (deletedMilestones.isNotEmpty) {
      final goalIds = deletedMilestones
          .map((milestone) => milestone.goalId)
          .where((id) => !deletedGoalIds.contains(id))
          .toSet();
      final goals = goalIds.isEmpty
          ? <LongTermGoal>[]
          : await (select(longTermGoals)..where((g) => g.id.isIn(goalIds))).get();
      final goalTitles = {for (final goal in goals) goal.id: goal.title};
      entries.addAll([
        for (final milestone in deletedMilestones)
          if (!deletedGoalIds.contains(milestone.goalId))
            TrashEntry(
              category: TrashCategory.milestone,
              id: milestone.id,
              title: milestone.title,
              subtitle: 'Milestone of ${goalTitles[milestone.goalId] ?? 'a goal'}',
              deletedAt: milestone.deletedAt!,
            ),
      ]);
    }

    entries.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return entries;
  }

  Future<int> deletedCount() async {
    Future<int> countOf(
      TableInfo table,
      Expression<bool> Function() where,
    ) async {
      final count = table.rowId.count();
      final query = selectOnly(table)
        ..addColumns([count])
        ..where(where());
      final row = await query.getSingle();
      return row.read(count) ?? 0;
    }

    return await countOf(
          tasks,
          () => tasks.deletedAt.isNotNull() & tasks.parentTaskId.isNull(),
        ) +
        await countOf(habits, () => habits.deletedAt.isNotNull()) +
        await countOf(
          journalEntries,
          () => journalEntries.deletedAt.isNotNull(),
        ) +
        await countOf(
          longTermGoals,
          () => longTermGoals.deletedAt.isNotNull(),
        ) +
        await countOf(milestones, () => milestones.deletedAt.isNotNull());
  }

  /// Permanently removes anything deleted before [cutoff]. Runs in one
  /// transaction so a failure cannot leave a half-purged task tree.
  Future<int> purgeExpired(DateTime cutoff) async {
    var purged = 0;
    await db.transaction(() async {
      final tasksToPurge =
          await (select(tasks)..where(
                (t) =>
                    t.deletedAt.isNotNull() &
                    t.deletedAt.isSmallerThanValue(cutoff),
              ))
              .get();
      for (final task in tasksToPurge) {
        await (delete(
          tasks,
        )..where((t) => t.id.equals(task.id) | t.parentTaskId.equals(task.id))).go();
        purged++;
      }

      purged +=
          await (delete(habits)..where(
                (h) =>
                    h.deletedAt.isNotNull() &
                    h.deletedAt.isSmallerThanValue(cutoff),
              ))
              .go();
      purged +=
          await (delete(journalEntries)..where(
                (e) =>
                    e.deletedAt.isNotNull() &
                    e.deletedAt.isSmallerThanValue(cutoff),
              ))
              .go();
      purged +=
          await (delete(longTermGoals)..where(
                (g) =>
                    g.deletedAt.isNotNull() &
                    g.deletedAt.isSmallerThanValue(cutoff),
              ))
              .go();
      purged +=
          await (delete(milestones)..where(
                (m) =>
                    m.deletedAt.isNotNull() &
                    m.deletedAt.isSmallerThanValue(cutoff),
              ))
              .go();
    });
    return purged;
  }

  Future<void> restore(TrashCategory category, int id) async {
    final now = DateTime.now();
    switch (category) {
      case TrashCategory.task:
        await db.transaction(() async {
          await (update(
            tasks,
          )..where((t) => t.id.equals(id) | t.parentTaskId.equals(id))).write(
            TasksCompanion(deletedAt: const Value(null), updatedAt: Value(now)),
          );
        });
      case TrashCategory.habit:
        await (update(habits)..where((h) => h.id.equals(id))).write(
          HabitsCompanion(deletedAt: const Value(null), updatedAt: Value(now)),
        );
      case TrashCategory.journal:
        await (update(journalEntries)..where((e) => e.id.equals(id))).write(
          JournalEntriesCompanion(
            deletedAt: const Value(null),
            updatedAt: Value(now),
          ),
        );
      case TrashCategory.goal:
        await (update(longTermGoals)..where((g) => g.id.equals(id))).write(
          LongTermGoalsCompanion(
            deletedAt: const Value(null),
            updatedAt: Value(now),
          ),
        );
      case TrashCategory.milestone:
        await (update(milestones)..where((m) => m.id.equals(id))).write(
          MilestonesCompanion(
            deletedAt: const Value(null),
            updatedAt: Value(now),
          ),
        );
    }
  }

  /// Irreversible. Deleting a task tree or a goal also removes its children
  /// through the cascade relationships.
  Future<void> purge(TrashCategory category, int id) async {
    switch (category) {
      case TrashCategory.task:
        await (delete(
          tasks,
        )..where((t) => t.id.equals(id) | t.parentTaskId.equals(id))).go();
      case TrashCategory.habit:
        await (delete(habits)..where((h) => h.id.equals(id))).go();
      case TrashCategory.journal:
        await (delete(journalEntries)..where((e) => e.id.equals(id))).go();
      case TrashCategory.goal:
        await (delete(longTermGoals)..where((g) => g.id.equals(id))).go();
      case TrashCategory.milestone:
        await (delete(milestones)..where((m) => m.id.equals(id))).go();
    }
  }

  Future<void> purgeAll() async {
    await db.transaction(() async {
      await delete(tasks).go();
      await delete(habits).go();
      await delete(journalEntries).go();
      await delete(longTermGoals).go();
      await delete(milestones).go();
    });
  }
}

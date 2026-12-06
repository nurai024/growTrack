import 'dart:async';

import 'package:drift/drift.dart';

import '../../../core/constants/enums.dart';
import '../../../domain/goal_progress.dart' as domain;
import '../app_database.dart';
import '../tables.dart';

part 'long_term_goal_dao.g.dart';

/// A goal joined with the rows needed to show and compute its progress.
class GoalSummary {
  const GoalSummary({
    required this.goal,
    required this.milestones,
    required this.progress,
  });

  final LongTermGoal goal;
  final List<Milestone> milestones;
  final domain.GoalProgressInfo progress;
}

@DriftAccessor(
  tables: [
    LongTermGoals,
    Milestones,
    Tasks,
    HabitEntries,
    Habits,
    FocusSessions,
  ],
)
class LongTermGoalDao extends DatabaseAccessor<AppDatabase>
    with _$LongTermGoalDaoMixin {
  LongTermGoalDao(super.db);

  /// Goals plus derived progress. The update stream includes milestones and the
  /// tracked sources, so logging a task or habit refreshes goal cards live.
  Stream<List<GoalSummary>> watchSummaries() async* {
    yield await loadSummaries();
    final updates = db.tableUpdates(
      TableUpdateQuery.onAllTables([
        longTermGoals,
        milestones,
        tasks,
        habitEntries,
        focusSessions,
      ]),
    );
    await for (final _ in updates) {
      yield await loadSummaries();
    }
  }

  Future<List<GoalSummary>> loadSummaries() async {
    final goals =
        await (select(longTermGoals)
              ..where((g) => g.deletedAt.isNull())
              ..orderBy([
                (g) => OrderingTerm(
                  expression: g.createdAt,
                  mode: OrderingMode.desc,
                ),
              ]))
            .get();
    final summaries = <GoalSummary>[];
    for (final goal in goals) {
      final goalMilestones =
          await (select(milestones)
                ..where(
                  (m) => m.goalId.equals(goal.id) & m.deletedAt.isNull(),
                )
                ..orderBy([
                  (m) => OrderingTerm(expression: m.isCompleted),
                  (m) => OrderingTerm(expression: m.sortOrder),
                  (m) => OrderingTerm(expression: m.id),
                ]))
              .get();
      final tracked = await _trackedValue(goal);
      summaries.add(
        GoalSummary(
          goal: goal,
          milestones: goalMilestones,
          progress: domain.GoalProgressCalculator.compute(
            source: goal.progressSource,
            manualProgress: goal.manualProgress,
            targetValue: goal.targetValue,
            milestoneCompletion: [
              for (final milestone in goalMilestones) milestone.isCompleted,
            ],
            trackedValue: tracked,
          ),
        ),
      );
    }
    return summaries;
  }

  Stream<LongTermGoal?> watchGoal(int id) => (select(longTermGoals)..where(
    (g) => g.id.equals(id) & g.deletedAt.isNull(),
  )).watchSingleOrNull();

  Future<LongTermGoal?> findGoal(int id) => (select(
    longTermGoals,
  )..where((g) => g.id.equals(id) & g.deletedAt.isNull())).getSingleOrNull();

  Stream<List<Milestone>> watchMilestones(int goalId) {
    return (select(milestones)
          ..where(
            (m) => m.goalId.equals(goalId) & m.deletedAt.isNull(),
          )
          ..orderBy([
            (m) => OrderingTerm(expression: m.isCompleted),
            (m) => OrderingTerm(expression: m.sortOrder),
            (m) => OrderingTerm(expression: m.id),
          ]))
        .watch();
  }

  Future<List<Milestone>> milestonesOf(int goalId) => (select(
    milestones,
  )..where((m) => m.goalId.equals(goalId) & m.deletedAt.isNull())).get();

  Future<int> createGoal(LongTermGoalsCompanion entry) =>
      into(longTermGoals).insert(entry);

  Future<bool> updateGoal(LongTermGoalsCompanion entry) async {
    if (!entry.id.present) return false;
    final updated = await (update(
      longTermGoals,
    )..where((g) => g.id.equals(entry.id.value))).write(entry);
    return updated > 0;
  }

  /// Soft deletion. Milestones stay attached and become visible again if the
  /// goal is restored; a permanent purge cascades them.
  Future<void> deleteGoal(int id) =>
      (update(longTermGoals)..where((g) => g.id.equals(id))).write(
        LongTermGoalsCompanion(
          deletedAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<void> setCompleted(int id, bool completed) {
    final now = DateTime.now();
    return (update(longTermGoals)..where((g) => g.id.equals(id))).write(
      LongTermGoalsCompanion(
        completedAt: Value(completed ? now : null),
        archivedAt: const Value(null),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> setArchived(int id, bool archived) {
    final now = DateTime.now();
    return (update(longTermGoals)..where((g) => g.id.equals(id))).write(
      LongTermGoalsCompanion(
        archivedAt: Value(archived ? now : null),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> setManualProgress(int id, double value) async {
    await (update(longTermGoals)..where((g) => g.id.equals(id))).write(
      LongTermGoalsCompanion(
        manualProgress: Value(value),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> addMilestone(MilestonesCompanion entry) =>
      into(milestones).insert(entry);

  Future<int> nextMilestoneOrder(int goalId) async {
    final maxOrder = milestones.sortOrder.max();
    final query = selectOnly(milestones)
      ..addColumns([maxOrder])
      ..where(milestones.goalId.equals(goalId));
    final row = await query.getSingle();
    return (row.read(maxOrder) ?? -1) + 1;
  }

  Future<void> updateMilestone(MilestonesCompanion entry) async {
    if (!entry.id.present) return;
    await (update(
      milestones,
    )..where((m) => m.id.equals(entry.id.value))).write(entry);
  }

  Future<void> setMilestoneCompleted(int id, bool completed) {
    final now = DateTime.now();
    return (update(milestones)..where((m) => m.id.equals(id))).write(
      MilestonesCompanion(
        isCompleted: Value(completed),
        completedAt: Value(completed ? now : null),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> deleteMilestone(int id) =>
      (update(milestones)..where((m) => m.id.equals(id))).write(
        MilestonesCompanion(
          deletedAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<void> clearAll() async {
    await delete(milestones).go();
    await delete(longTermGoals).go();
  }

  Future<double> _trackedValue(LongTermGoal goal) async {
    switch (goal.progressSource) {
      case GoalProgressSource.manual:
        return 0;
      case GoalProgressSource.completedTasks:
        final count = tasks.id.count();
        final query = selectOnly(tasks)
          ..addColumns([count])
          ..where(
            tasks.isCompleted.equals(true) &
                tasks.deletedAt.isNull() &
                tasks.parentTaskId.isNull() &
                tasks.completedAt.isBiggerOrEqualValue(goal.createdAt),
          );
        final row = await query.getSingle();
        return (row.read(count) ?? 0).toDouble();
      case GoalProgressSource.habit:
        final habitId = goal.linkedHabitId;
        if (habitId == null) return 0;
        return (await db.habitDao.completedCountSince(
          habitId,
          goal.createdAt,
        )).toDouble();
      case GoalProgressSource.focusMinutes:
        final sum = focusSessions.elapsedSeconds.sum();
        final query = selectOnly(focusSessions)
          ..addColumns([sum])
          ..where(
            focusSessions.phase.equalsValue(FocusPhase.focus) &
                focusSessions.status.equalsValue(FocusStatus.completed) &
                focusSessions.startedAt.isBiggerOrEqualValue(goal.createdAt),
          );
        final row = await query.getSingle();
        return ((row.read(sum) ?? 0) / 60).floorToDouble();
    }
  }
}

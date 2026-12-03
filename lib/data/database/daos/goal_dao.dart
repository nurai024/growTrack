import 'package:drift/drift.dart';

import '../app_database.dart';

import '../../../core/constants/enums.dart';
import '../tables.dart';

part 'goal_dao.g.dart';

/// A daily goal joined with its accumulated progress.
class GoalWithProgress {
  const GoalWithProgress({required this.goal, required this.achievedHours});

  final DailyGoal goal;
  final double achievedHours;

  double get ratio {
    if (goal.targetHours <= 0) return 0;
    return (achievedHours / goal.targetHours).clamp(0, 1).toDouble();
  }

  double get percent => ratio * 100;
}

@DriftAccessor(tables: [DailyGoals, GoalProgress])
class GoalDao extends DatabaseAccessor<AppDatabase> with _$GoalDaoMixin {
  GoalDao(super.db);

  Stream<List<GoalWithProgress>> watchDay(DateTime day) {
    final date = _day(day);
    final achieved = goalProgress.achievedHours.sum();

    final query =
        select(dailyGoals).join([
            leftOuterJoin(
              goalProgress,
              goalProgress.goalId.equalsExp(dailyGoals.id),
            ),
          ])
          ..where(dailyGoals.date.equals(date))
          ..addColumns([achieved])
          ..groupBy([dailyGoals.id])
          ..orderBy([OrderingTerm(expression: dailyGoals.type)]);

    return query.watch().map(
      (rows) => rows
          .map(
            (row) => GoalWithProgress(
              goal: row.readTable(dailyGoals),
              achievedHours: row.read(achieved) ?? 0,
            ),
          )
          .toList(),
    );
  }

  Stream<List<GoalWithProgress>> watchAllDays() {
    final achieved = goalProgress.achievedHours.sum();
    final query =
        select(dailyGoals).join([
            leftOuterJoin(
              goalProgress,
              goalProgress.goalId.equalsExp(dailyGoals.id),
            ),
          ])
          ..addColumns([achieved])
          ..groupBy([dailyGoals.id])
          ..orderBy([
            OrderingTerm(expression: dailyGoals.date, mode: OrderingMode.desc),
          ])
          ..limit(60);

    return query.watch().map(
      (rows) => rows
          .map(
            (row) => GoalWithProgress(
              goal: row.readTable(dailyGoals),
              achievedHours: row.read(achieved) ?? 0,
            ),
          )
          .toList(),
    );
  }

  Future<DailyGoal?> findGoal(DateTime day, GoalType type) {
    return (select(dailyGoals)
          ..where((g) => g.date.equals(_day(day)) & g.type.equalsValue(type)))
        .getSingleOrNull();
  }

  /// Creates or updates the target for a day/type pair.
  Future<DailyGoal> setTarget({
    required DateTime day,
    required GoalType type,
    required double targetHours,
  }) async {
    final existing = await findGoal(day, type);
    if (existing != null) {
      await (update(dailyGoals)..where((g) => g.id.equals(existing.id))).write(
        DailyGoalsCompanion(targetHours: Value(targetHours)),
      );
      return existing.copyWith(targetHours: targetHours);
    }
    final id = await into(dailyGoals).insert(
      DailyGoalsCompanion.insert(
        date: _day(day),
        type: type,
        targetHours: targetHours,
        createdAt: DateTime.now(),
      ),
    );
    return DailyGoal(
      id: id,
      date: _day(day),
      type: type,
      targetHours: targetHours,
      createdAt: DateTime.now(),
    );
  }

  /// Records one activity session against a goal.
  ///
  /// Sessions are additive: logging twice deliberately creates two rows and
  /// therefore adds both amounts. When [sessionKey] is supplied the insert is
  /// idempotent, so replaying the same user action (double tap, retry after a
  /// transient error) cannot double-count. The read-modify-write runs inside a
  /// transaction so concurrent logs cannot overwrite each other's total.
  Future<void> addProgress({
    required DailyGoal goal,
    required double hoursToAdd,
    String? sessionKey,
  }) async {
    if (hoursToAdd <= 0) return;
    await transaction(() async {
      final total = await _totalFor(goal.id);
      final next = (total + hoursToAdd).clamp(0, 24).toDouble();
      final delta = next - total;
      if (delta <= 0) return;
      await into(goalProgress).insert(
        GoalProgressCompanion.insert(
          goalId: goal.id,
          date: _day(DateTime.now()),
          achievedHours: delta,
          sessionKey: Value(sessionKey),
          createdAt: DateTime.now(),
        ),
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  /// Sets the accumulated total to [achievedHours] by recording only the
  /// difference. Repeating the same call is a no-op because the delta becomes
  /// zero, and the whole read/write pair is transactional.
  Future<void> setProgress({
    required DailyGoal goal,
    required double achievedHours,
  }) async {
    await transaction(() async {
      final total = await _totalFor(goal.id);
      final delta = achievedHours - total;
      if (delta == 0) return;
      await into(goalProgress).insert(
        GoalProgressCompanion.insert(
          goalId: goal.id,
          date: _day(DateTime.now()),
          achievedHours: delta,
          createdAt: DateTime.now(),
        ),
      );
    });
  }

  /// Number of recorded sessions for a goal, kept separate from the summed
  /// total so the UI can distinguish one long session from several short ones.
  Future<int> sessionCount(int goalId) async {
    final query = selectOnly(goalProgress)
      ..addColumns([goalProgress.id.count()])
      ..where(goalProgress.goalId.equals(goalId));
    final row = await query.getSingle();
    return row.read(goalProgress.id.count()) ?? 0;
  }

  Future<double> _totalFor(int goalId) async {
    final sum = goalProgress.achievedHours.sum();
    final query = selectOnly(goalProgress)
      ..addColumns([sum])
      ..where(goalProgress.goalId.equals(goalId));
    final row = await query.getSingle();
    return row.read(sum) ?? 0;
  }

  Future<void> clearAll() async {
    await delete(goalProgress).go();
    await delete(dailyGoals).go();
  }

  /// Achieved/target ratios for a date range, used by the insights engine.
  Future<Map<GoalType, double>> completionForRange(
    DateTime from,
    DateTime to,
  ) async {
    final goals =
        await (select(dailyGoals)..where(
              (g) =>
                  g.date.isBiggerOrEqualValue(_day(from)) &
                  g.date.isSmallerThanValue(_day(to)),
            ))
            .get();
    if (goals.isEmpty) return {};

    final achievedSum = goalProgress.achievedHours.sum();
    final query = selectOnly(goalProgress)
      ..addColumns([achievedSum, goalProgress.goalId])
      ..where(goalProgress.goalId.isIn(goals.map((g) => g.id)))
      ..groupBy([goalProgress.goalId]);
    final rows = await query.get();

    final achievedByGoal = <int, double>{
      for (final row in rows)
        row.read(goalProgress.goalId)!: row.read(achievedSum) ?? 0,
    };

    final targets = <GoalType, double>{};
    final achieved = <GoalType, double>{};
    for (final goal in goals) {
      targets[goal.type] = (targets[goal.type] ?? 0) + goal.targetHours;
      achieved[goal.type] =
          (achieved[goal.type] ?? 0) + (achievedByGoal[goal.id] ?? 0);
    }

    return {
      for (final entry in targets.entries)
        if (entry.value > 0)
          entry.key: ((achieved[entry.key] ?? 0) / entry.value)
              .clamp(0, 1)
              .toDouble(),
    };
  }

  /// All-time achieved hours per goal type. Used for achievements and the
  /// study/reading insight, never for a single-day percentage.
  Future<Map<GoalType, double>> achievedHoursByType() async {
    final goals = await select(dailyGoals).get();
    if (goals.isEmpty) return {};

    final sum = goalProgress.achievedHours.sum();
    final query = selectOnly(goalProgress)
      ..addColumns([sum, goalProgress.goalId])
      ..groupBy([goalProgress.goalId]);
    final rows = await query.get();
    final achievedByGoal = <int, double>{
      for (final row in rows)
        row.read(goalProgress.goalId)!: row.read(sum) ?? 0,
    };

    final totals = <GoalType, double>{};
    for (final goal in goals) {
      totals[goal.type] = (totals[goal.type] ?? 0) +
          (achievedByGoal[goal.id] ?? 0);
    }
    return totals;
  }

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

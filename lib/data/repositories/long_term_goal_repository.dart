import 'package:drift/drift.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/app_date.dart';
import '../database/app_database.dart';
import '../database/daos/long_term_goal_dao.dart';

export '../database/daos/long_term_goal_dao.dart' show GoalSummary;

/// Long-term goals, their milestones and honest progress updates.
class LongTermGoalRepository {
  LongTermGoalRepository(this._dao);

  final LongTermGoalDao _dao;

  Stream<List<GoalSummary>> watchSummaries() => _dao.watchSummaries();

  Stream<LongTermGoal?> watchGoal(int id) => _dao.watchGoal(id);

  Stream<List<Milestone>> watchMilestones(int goalId) =>
      _dao.watchMilestones(goalId);

  Future<LongTermGoal?> findById(int id) => _dao.findGoal(id);

  Future<int> createGoal({
    required String title,
    String description = '',
    required GoalCategory category,
    DateTime? deadline,
    double targetValue = 0,
    String unit = '',
    GoalProgressSource progressSource = GoalProgressSource.manual,
    int? linkedHabitId,
    double manualProgress = 0,
  }) {
    final cleanTitle = _validTitle(title);
    _validateGoal(
      targetValue: targetValue,
      unit: unit,
      source: progressSource,
      linkedHabitId: linkedHabitId,
      manualProgress: manualProgress,
    );
    final now = DateTime.now();
    return _dao.createGoal(
      LongTermGoalsCompanion.insert(
        title: cleanTitle,
        description: Value(description.trim()),
        category: category,
        deadline: Value(deadline == null ? null : AppDate.dateOnly(deadline)),
        targetValue: Value(targetValue),
        unit: Value(unit.trim()),
        progressSource: Value(progressSource),
        linkedHabitId: Value(linkedHabitId),
        manualProgress: Value(manualProgress),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> updateGoal({
    required int id,
    required String title,
    String description = '',
    required GoalCategory category,
    DateTime? deadline,
    required double targetValue,
    String unit = '',
    required GoalProgressSource progressSource,
    int? linkedHabitId,
    required double manualProgress,
  }) async {
    final cleanTitle = _validTitle(title);
    _validateGoal(
      targetValue: targetValue,
      unit: unit,
      source: progressSource,
      linkedHabitId: linkedHabitId,
      manualProgress: manualProgress,
    );
    final updated = await _dao.updateGoal(
      LongTermGoalsCompanion(
        id: Value(id),
        title: Value(cleanTitle),
        description: Value(description.trim()),
        category: Value(category),
        deadline: Value(deadline == null ? null : AppDate.dateOnly(deadline)),
        targetValue: Value(targetValue),
        unit: Value(unit.trim()),
        progressSource: Value(progressSource),
        linkedHabitId: Value(linkedHabitId),
        manualProgress: Value(manualProgress),
        updatedAt: Value(DateTime.now()),
      ),
    );
    if (!updated) throw const NotFoundException('That goal no longer exists.');
  }

  Future<void> setCompleted(int id, bool completed) =>
      _dao.setCompleted(id, completed);

  Future<void> setArchived(int id, bool archived) =>
      _dao.setArchived(id, archived);

  Future<void> deleteGoal(int id) => _dao.deleteGoal(id);

  /// Only manual goals accept a progress edit. Tracked goals derive their
  /// value, so editing them would either lie or double-count.
  Future<void> setManualProgress(int id, double value) async {
    final goal = await _dao.findGoal(id);
    if (goal == null) {
      throw const NotFoundException('That goal no longer exists.');
    }
    if (goal.progressSource != GoalProgressSource.manual) {
      throw const ValidationException(
        'This goal tracks real activity, so its progress updates automatically.',
      );
    }
    if (value.isNaN || value.isInfinite || value < 0) {
      throw const ValidationException('Progress cannot be negative.');
    }
    if (goal.targetValue > 0 && value > goal.targetValue) {
      throw ValidationException(
        'Progress cannot exceed the target (${_format(goal.targetValue)}).',
      );
    }
    await _dao.setManualProgress(id, value);
  }

  Future<int> addMilestone({
    required int goalId,
    required String title,
    DateTime? dueDate,
  }) async {
    final clean = _validTitle(title);
    final order = await _dao.nextMilestoneOrder(goalId);
    final now = DateTime.now();
    return _dao.addMilestone(
      MilestonesCompanion.insert(
        goalId: goalId,
        title: clean,
        dueDate: Value(dueDate == null ? null : AppDate.dateOnly(dueDate)),
        sortOrder: Value(order),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> renameMilestone(int id, String title) {
    return _dao.updateMilestone(
      MilestonesCompanion(
        id: Value(id),
        title: Value(_validTitle(title)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> toggleMilestone(int id, bool completed) =>
      _dao.setMilestoneCompleted(id, completed);

  Future<void> deleteMilestone(int id) => _dao.deleteMilestone(id);

  static String _validTitle(String title) {
    final clean = title.trim();
    if (clean.isEmpty) throw const ValidationException('Give it a name.');
    if (clean.length > 160) {
      throw const ValidationException('Keep the name under 160 characters.');
    }
    return clean;
  }

  static void _validateGoal({
    required double targetValue,
    required String unit,
    required GoalProgressSource source,
    required int? linkedHabitId,
    required double manualProgress,
  }) {
    if (targetValue.isNaN || targetValue.isInfinite || targetValue < 0) {
      throw const ValidationException('Target must be zero or more.');
    }
    if (targetValue > 1000000) {
      throw const ValidationException('That target is too large.');
    }
    if (unit.trim().length > 16) {
      throw const ValidationException('Keep the unit under 16 characters.');
    }
    if (source != GoalProgressSource.manual && targetValue <= 0) {
      throw const ValidationException(
        'Set a target so tracked progress has something to measure.',
      );
    }
    if (source == GoalProgressSource.habit && linkedHabitId == null) {
      throw const ValidationException('Choose the habit to track.');
    }
    if (manualProgress.isNaN ||
        manualProgress.isInfinite ||
        manualProgress < 0) {
      throw const ValidationException('Progress cannot be negative.');
    }
    if (targetValue > 0 && manualProgress > targetValue) {
      throw const ValidationException('Progress cannot exceed the target.');
    }
  }

  static String _format(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';
}

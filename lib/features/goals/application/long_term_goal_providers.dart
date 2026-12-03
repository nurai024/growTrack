import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/long_term_goal_repository.dart';

final goalSummariesProvider = StreamProvider<List<GoalSummary>>(
  (ref) => ref.watch(longTermGoalRepositoryProvider).watchSummaries(),
);

final goalDetailProvider = StreamProvider.family<LongTermGoal?, int>(
  (ref, id) => ref.watch(longTermGoalRepositoryProvider).watchGoal(id),
);

final goalMilestonesProvider = StreamProvider.family<List<Milestone>, int>(
  (ref, id) => ref.watch(longTermGoalRepositoryProvider).watchMilestones(id),
);

class GoalActionState {
  const GoalActionState({this.busy = false, this.error, this.message});

  final bool busy;
  final String? error;
  final String? message;
}

class GoalActionController extends Notifier<GoalActionState> {
  @override
  GoalActionState build() => const GoalActionState();

  LongTermGoalRepository get _repository =>
      ref.read(longTermGoalRepositoryProvider);

  Future<int?> create({
    required String title,
    required String description,
    required GoalCategory category,
    required DateTime? deadline,
    required double targetValue,
    required String unit,
    required GoalProgressSource source,
    required int? linkedHabitId,
    required double manualProgress,
  }) async {
    state = const GoalActionState(busy: true);
    try {
      final id = await _repository.createGoal(
        title: title,
        description: description,
        category: category,
        deadline: deadline,
        targetValue: targetValue,
        unit: unit,
        progressSource: source,
        linkedHabitId: linkedHabitId,
        manualProgress: manualProgress,
      );
      state = const GoalActionState(message: 'Goal created');
      return id;
    } on AppException catch (error) {
      state = GoalActionState(error: error.message);
      return null;
    }
  }

  Future<bool> update({
    required int id,
    required String title,
    required String description,
    required GoalCategory category,
    required DateTime? deadline,
    required double targetValue,
    required String unit,
    required GoalProgressSource source,
    required int? linkedHabitId,
    required double manualProgress,
  }) async {
    state = const GoalActionState(busy: true);
    try {
      await _repository.updateGoal(
        id: id,
        title: title,
        description: description,
        category: category,
        deadline: deadline,
        targetValue: targetValue,
        unit: unit,
        progressSource: source,
        linkedHabitId: linkedHabitId,
        manualProgress: manualProgress,
      );
      state = const GoalActionState(message: 'Goal updated');
      return true;
    } on AppException catch (error) {
      state = GoalActionState(error: error.message);
      return false;
    }
  }

  Future<void> setCompleted(int id, bool completed) => _run(
    () => _repository.setCompleted(id, completed),
    completed ? 'Goal completed' : 'Goal reopened',
  );

  Future<void> setArchived(int id, bool archived) => _run(
    () => _repository.setArchived(id, archived),
    archived ? 'Goal archived' : 'Goal restored',
  );

  Future<void> delete(int id) =>
      _run(() => _repository.deleteGoal(id), 'Goal deleted');

  Future<void> setManualProgress(int id, double value) =>
      _run(() => _repository.setManualProgress(id, value), 'Progress saved');

  Future<void> addMilestone({
    required int goalId,
    required String title,
    DateTime? dueDate,
  }) => _run(
    () => _repository.addMilestone(
      goalId: goalId,
      title: title,
      dueDate: dueDate,
    ),
    'Milestone added',
  );

  Future<void> renameMilestone(int id, String title) =>
      _run(() => _repository.renameMilestone(id, title), 'Milestone renamed');

  Future<void> toggleMilestone(int id, bool completed) => _run(
    () => _repository.toggleMilestone(id, completed),
    completed ? 'Milestone complete' : 'Milestone reopened',
  );

  Future<void> deleteMilestone(int id) =>
      _run(() => _repository.deleteMilestone(id), 'Milestone removed');

  Future<void> _run(Future<void> Function() action, String success) async {
    if (state.busy) return;
    state = const GoalActionState(busy: true);
    try {
      await action();
      state = GoalActionState(message: success);
    } on AppException catch (error) {
      state = GoalActionState(error: error.message);
    }
  }

  void clearFeedback() => state = const GoalActionState();
}

final goalActionProvider =
    NotifierProvider<GoalActionController, GoalActionState>(
      GoalActionController.new,
    );

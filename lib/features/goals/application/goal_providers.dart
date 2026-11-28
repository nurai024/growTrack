import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/goal_repository.dart';

final goalsForDayProvider =
    StreamProvider.family<List<GoalWithProgress>, DateTime>(
      (ref, day) =>
          ref.watch(goalRepositoryProvider).watchDay(AppDate.dateOnly(day)),
    );

final goalHistoryProvider = StreamProvider<List<GoalWithProgress>>(
  (ref) => ref.watch(goalRepositoryProvider).watchRecentDays(),
);

class GoalActionState {
  const GoalActionState({this.busy = false, this.error, this.message});

  final bool busy;
  final String? error;
  final String? message;
}

/// Handles target editing and progress logging for the goals screen.
class GoalsController extends Notifier<GoalActionState> {
  @override
  GoalActionState build() => const GoalActionState();

  Future<bool> setTarget({
    required DateTime day,
    required GoalType type,
    required double hours,
  }) async {
    state = const GoalActionState(busy: true);
    try {
      await ref
          .read(goalRepositoryProvider)
          .setTarget(day: day, type: type, targetHours: hours);
      state = const GoalActionState(message: 'Target updated');
      return true;
    } on AppException catch (error) {
      state = GoalActionState(error: error.message);
      return false;
    }
  }

  Future<bool> logProgress({
    required GoalWithProgress goal,
    required double hours,
  }) async {
    // Ignore taps that arrive while the previous log is still being written so
    // an accidental double tap cannot create two sessions.
    if (state.busy) return false;
    state = const GoalActionState(busy: true);
    try {
      await ref
          .read(goalRepositoryProvider)
          .logProgress(
            goal: goal,
            hours: hours,
            sessionKey: GoalRepository.newSessionKey(),
          );
      state = const GoalActionState(message: 'Progress saved');
      return true;
    } on AppException catch (error) {
      state = GoalActionState(error: error.message);
      return false;
    }
  }

  /// Creates the four default goals for a day that has none yet.
  Future<void> ensureDefaults(
    DateTime day,
    List<GoalWithProgress> existing,
  ) async {
    final types = existing.map((goal) => goal.goal.type).toSet();
    final repository = ref.read(goalRepositoryProvider);
    for (final type in GoalType.values) {
      if (types.contains(type)) continue;
      final target = switch (type) {
        GoalType.study => 2.0,
        GoalType.workout => 1.0,
        GoalType.reading => 0.5,
        GoalType.personal => 1.0,
      };
      await repository.setTarget(day: day, type: type, targetHours: target);
    }
  }
}

final goalsControllerProvider =
    NotifierProvider<GoalsController, GoalActionState>(GoalsController.new);

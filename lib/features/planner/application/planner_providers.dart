import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/providers/clock_providers.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';

/// Day currently shown by the planner. Follows midnight and resets to today
/// when the app resumes on a new day only if the user was already on today.
class PlannerDayController extends Notifier<DateTime> {
  @override
  DateTime build() => ref.watch(todayProvider);

  void select(DateTime day) => state = AppDate.dateOnly(day);

  void shift(int days) => state = AppDate.addDays(state, days);

  void jumpToToday() => state = ref.read(todayProvider);
}

final plannerDayProvider = NotifierProvider<PlannerDayController, DateTime>(
  PlannerDayController.new,
);

final plannerBlocksProvider =
    StreamProvider.family<List<ScheduleBlock>, DateTime>(
      (ref, day) => ref.watch(scheduleRepositoryProvider).watchDay(day),
    );

class PlannerActionState {
  const PlannerActionState({this.busy = false, this.error});

  final bool busy;
  final String? error;
}

/// Owns planner writes so the screen only renders state and calls intent
/// methods. Validation errors are surfaced verbatim, including the conflicting
/// block name from [ScheduleConflictException].
class PlannerController extends Notifier<PlannerActionState> {
  @override
  PlannerActionState build() => const PlannerActionState();

  Future<bool> addBlock({
    required DateTime day,
    required int startMinute,
    required int endMinute,
    required String title,
    required ScheduleKind kind,
    int? taskId,
    String note = '',
    int reminderMinutes = -1,
  }) {
    return _run(
      () => ref
          .read(scheduleRepositoryProvider)
          .addBlock(
            day: day,
            startMinute: startMinute,
            endMinute: endMinute,
            title: title,
            kind: kind,
            taskId: taskId,
            note: note,
            reminderMinutes: reminderMinutes,
          ),
    );
  }

  Future<bool> updateBlock({
    required int id,
    required DateTime day,
    required int startMinute,
    required int endMinute,
    required String title,
    required ScheduleKind kind,
    int? taskId,
    String note = '',
    int reminderMinutes = -1,
  }) {
    return _run(
      () => ref
          .read(scheduleRepositoryProvider)
          .updateBlock(
            id: id,
            day: day,
            startMinute: startMinute,
            endMinute: endMinute,
            title: title,
            kind: kind,
            taskId: taskId,
            note: note,
            reminderMinutes: reminderMinutes,
          ),
    );
  }

  Future<bool> reschedule(int id, int newStartMinute) => _run(
    () => ref
        .read(scheduleRepositoryProvider)
        .rescheduleBlock(id, newStartMinute),
  );

  Future<bool> deleteBlock(int id) =>
      _run(() => ref.read(scheduleRepositoryProvider).deleteBlock(id));

  /// Schedules an open task into the first free slot of the selected day.
  Future<bool> scheduleTask(Task task, DateTime day) async {
    final duration = task.estimatedMinutes ?? 30;
    return _run(() async {
      final start = await ref
          .read(scheduleRepositoryProvider)
          .nextFreeMinute(day: day, durationMinutes: duration);
      if (start == null) {
        throw const ValidationException(
          'No free slot is left on this day. Move a block or shorten it.',
        );
      }
      await ref
          .read(scheduleRepositoryProvider)
          .addBlock(
            day: day,
            startMinute: start,
            endMinute: start + duration,
            title: task.title,
            kind: ScheduleKind.task,
            taskId: task.id,
            reminderMinutes: 10,
          );
    });
  }

  /// First free start for a new block of [durationMinutes].
  Future<int?> suggestedStart({
    required DateTime day,
    required int durationMinutes,
  }) => ref
      .read(scheduleRepositoryProvider)
      .nextFreeMinute(day: day, durationMinutes: durationMinutes);

  Future<List<ScheduleBlock>> blocksOf(DateTime day) =>
      ref.read(scheduleRepositoryProvider).blocksOn(day);

  void clearError() => state = const PlannerActionState();

  Future<bool> _run(Future<void> Function() action) async {
    if (state.busy) return false;
    state = const PlannerActionState(busy: true);
    try {
      await action();
      state = const PlannerActionState();
      return true;
    } on AppException catch (error) {
      state = PlannerActionState(error: error.message);
      return false;
    } catch (_) {
      state = const PlannerActionState(
        error: 'Could not update the schedule. Try again.',
      );
      return false;
    }
  }
}

final plannerControllerProvider =
    NotifierProvider<PlannerController, PlannerActionState>(
      PlannerController.new,
    );

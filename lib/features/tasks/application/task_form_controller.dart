import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../domain/recurrence.dart';

class TaskFormState {
  const TaskFormState({
    required this.title,
    required this.notes,
    required this.category,
    required this.priority,
    required this.dueDate,
    required this.isSaving,
    required this.error,
    required this.initialised,
    this.estimatedInput = '',
    this.recurrenceKind = RecurrenceKind.none,
    this.recurrenceIntervalInput = '1',
    this.recurrenceWeekdays = 0,
    this.recurrenceEndDate,
    this.recurrenceMode = RecurrenceMode.scheduled,
    this.reminderMinutes,
    this.savedTaskId,
    this.sourceTaskId,
  });

  factory TaskFormState.empty() => const TaskFormState(
    title: '',
    notes: '',
    category: TaskCategory.study,
    priority: TaskPriority.medium,
    dueDate: null,
    isSaving: false,
    error: null,
    initialised: false,
  );

  final String title;
  final String notes;
  final TaskCategory category;
  final TaskPriority priority;
  final DateTime? dueDate;
  final bool isSaving;
  final String? error;
  final bool initialised;
  final String estimatedInput;
  final RecurrenceKind recurrenceKind;
  final String recurrenceIntervalInput;
  final int recurrenceWeekdays;
  final DateTime? recurrenceEndDate;
  final RecurrenceMode recurrenceMode;

  /// Minutes from midnight on the due date, or null when disabled.
  final int? reminderMinutes;
  final int? savedTaskId;

  /// Id of the task this form was populated from (`null` for a new task).
  final int? sourceTaskId;

  bool get canSave => title.trim().isNotEmpty && !isSaving && formError == null;

  int? get estimatedMinutes {
    final raw = estimatedInput.trim();
    if (raw.isEmpty) return null;
    return int.tryParse(raw);
  }

  int get recurrenceInterval =>
      int.tryParse(recurrenceIntervalInput.trim()) ?? 0;

  RecurrenceRule get recurrence => RecurrenceRule(
    kind: recurrenceKind,
    interval: recurrenceInterval < 1 ? 1 : recurrenceInterval,
    weekdays: recurrenceWeekdays,
    endDate: recurrenceEndDate,
    mode: recurrenceMode,
  );

  /// Validation shared by the form and the repository call.
  String? get formError {
    final estimate = estimatedInput.trim();
    if (estimate.isNotEmpty) {
      final value = int.tryParse(estimate);
      if (value == null || value < 1 || value > 720) {
        return 'Estimated time must be 1–720 minutes.';
      }
    }
    if (recurrenceKind != RecurrenceKind.none) {
      if (recurrenceInterval < 1 || recurrenceInterval > 365) {
        return 'Repeat interval must be 1–365.';
      }
      if (recurrenceKind == RecurrenceKind.custom && recurrenceWeekdays == 0) {
        return 'Pick at least one weekday.';
      }
      if (recurrenceEndDate != null && dueDate != null) {
        if (AppDate.dateOnly(recurrenceEndDate!)
            .isBefore(AppDate.dateOnly(dueDate!))) {
          return 'The repeat end date cannot be before the deadline.';
        }
      }
    }
    return null;
  }

  TaskFormState copyWith({
    String? title,
    String? notes,
    TaskCategory? category,
    TaskPriority? priority,
    DateTime? dueDate,
    bool clearDueDate = false,
    bool? isSaving,
    String? error,
    bool clearError = false,
    bool? initialised,
    String? estimatedInput,
    RecurrenceKind? recurrenceKind,
    String? recurrenceIntervalInput,
    int? recurrenceWeekdays,
    DateTime? recurrenceEndDate,
    bool clearRecurrenceEndDate = false,
    RecurrenceMode? recurrenceMode,
    int? reminderMinutes,
    bool clearReminder = false,
    int? savedTaskId,
    int? sourceTaskId,
  }) {
    return TaskFormState(
      title: title ?? this.title,
      notes: notes ?? this.notes,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      isSaving: isSaving ?? this.isSaving,
      error: clearError ? null : (error ?? this.error),
      initialised: initialised ?? this.initialised,
      estimatedInput: estimatedInput ?? this.estimatedInput,
      recurrenceKind: recurrenceKind ?? this.recurrenceKind,
      recurrenceIntervalInput:
          recurrenceIntervalInput ?? this.recurrenceIntervalInput,
      recurrenceWeekdays: recurrenceWeekdays ?? this.recurrenceWeekdays,
      recurrenceEndDate: clearRecurrenceEndDate
          ? null
          : (recurrenceEndDate ?? this.recurrenceEndDate),
      recurrenceMode: recurrenceMode ?? this.recurrenceMode,
      reminderMinutes: clearReminder
          ? null
          : (reminderMinutes ?? this.reminderMinutes),
      savedTaskId: savedTaskId ?? this.savedTaskId,
      sourceTaskId: sourceTaskId ?? this.sourceTaskId,
    );
  }
}

/// Holds the create/edit task form state outside the widget so it survives
/// rebuilds and configuration changes.
class TaskFormController extends Notifier<TaskFormState> {
  @override
  TaskFormState build() => TaskFormState.empty();

  /// Called once per screen instance. Re-initialises when a different task is
  /// opened, so navigating between "new" and "edit" never leaks stale fields.
  /// A new-task form always starts clean: it has no id, so reusing the previous
  /// state would carry over a due date or repeat end date from another task.
  void initialiseFor(Task? task, {required int? taskId}) {
    if (taskId != null && state.initialised && state.sourceTaskId == taskId) {
      return;
    }
    state = task == null
        ? TaskFormState.empty().copyWith(
            initialised: true,
            sourceTaskId: taskId,
          )
        : TaskFormState(
            title: task.title,
            notes: task.notes,
            category: task.category,
            priority: task.priority,
            dueDate: task.dueDate,
            isSaving: false,
            error: null,
            initialised: true,
            estimatedInput: task.estimatedMinutes?.toString() ?? '',
            recurrenceKind: task.recurrenceKind,
            recurrenceIntervalInput: task.recurrenceInterval.toString(),
            recurrenceWeekdays: task.recurrenceWeekdays,
            recurrenceEndDate: task.recurrenceEndDate,
            recurrenceMode: task.recurrenceMode,
            reminderMinutes: task.reminderMinutes >= 0
                ? task.reminderMinutes
                : null,
            sourceTaskId: taskId,
          );
  }

  void setTitle(String value) => state = state.copyWith(title: value);
  void setNotes(String value) => state = state.copyWith(notes: value);
  void setCategory(TaskCategory value) =>
      state = state.copyWith(category: value);
  void setPriority(TaskPriority value) =>
      state = state.copyWith(priority: value);

  void setDueDate(DateTime? value) {
    state = value == null
        ? state.copyWith(clearDueDate: true, clearReminder: true)
        : state.copyWith(dueDate: value);
  }

  void setReminderMinutes(int? value) => state = value == null
      ? state.copyWith(clearReminder: true)
      : state.copyWith(reminderMinutes: value);

  void setEstimatedInput(String value) =>
      state = state.copyWith(estimatedInput: value, clearError: true);

  void setRecurrenceKind(RecurrenceKind value) {
    final needsAnchor = value != RecurrenceKind.none && state.dueDate == null;
    state = state.copyWith(
      recurrenceKind: value,
      // A series needs a starting day; make it visible instead of silently
      // leaving a repeating task with no future dates.
      dueDate: needsAnchor ? AppDate.today() : state.dueDate,
      recurrenceWeekdays:
          value == RecurrenceKind.custom && state.recurrenceWeekdays == 0
          ? 1 << ((state.dueDate ?? AppDate.today()).weekday - 1)
          : state.recurrenceWeekdays,
      clearError: true,
    );
  }

  void setRecurrenceInterval(String value) =>
      state = state.copyWith(recurrenceIntervalInput: value, clearError: true);

  void toggleRecurrenceWeekday(int weekday) {
    final bit = 1 << (weekday - 1);
    state = state.copyWith(
      recurrenceWeekdays: state.recurrenceWeekdays ^ bit,
      clearError: true,
    );
  }

  void setRecurrenceEndDate(DateTime? value) => state = value == null
      ? state.copyWith(clearRecurrenceEndDate: true)
      : state.copyWith(recurrenceEndDate: value);

  void setRecurrenceMode(RecurrenceMode value) =>
      state = state.copyWith(recurrenceMode: value);

  /// Returns true when the task was persisted.
  Future<bool> submit({int? taskId, bool applyToSeries = false}) async {
    if (!state.canSave) {
      state = state.copyWith(
        error: state.formError ?? 'Give the task a title.',
      );
      return false;
    }
    state = state.copyWith(isSaving: true, clearError: true);
    final repository = ref.read(taskRepositoryProvider);
    try {
      if (taskId == null) {
        final id = await repository.createTask(
          title: state.title,
          category: state.category,
          priority: state.priority,
          notes: state.notes,
          dueDate: state.dueDate,
          estimatedMinutes: state.estimatedMinutes,
          reminderMinutes: state.reminderMinutes,
          recurrence: state.recurrence,
        );
        state = state.copyWith(isSaving: false, savedTaskId: id);
      } else {
        await repository.updateTask(
          id: taskId,
          title: state.title,
          category: state.category,
          priority: state.priority,
          notes: state.notes,
          dueDate: state.dueDate,
          estimatedMinutes: state.estimatedMinutes,
          reminderMinutes: state.reminderMinutes,
          // A "this occurrence only" edit must not rewrite the series rule.
          recurrence: applyToSeries ? state.recurrence : null,
          applyToSeries: applyToSeries,
        );
        state = state.copyWith(isSaving: false, savedTaskId: taskId);
      }
      return true;
    } on AppException catch (error) {
      state = state.copyWith(isSaving: false, error: error.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSaving: false,
        error: 'Could not save the task. Try again.',
      );
      return false;
    }
  }
}

final taskFormControllerProvider =
    NotifierProvider<TaskFormController, TaskFormState>(TaskFormController.new);

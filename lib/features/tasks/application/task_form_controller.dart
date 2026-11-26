import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';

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
  final int? savedTaskId;

  /// Id of the task this form was populated from (`null` for a new task).
  final int? sourceTaskId;

  bool get canSave => title.trim().isNotEmpty && !isSaving;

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
  void initialiseFor(Task? task, {required int? taskId}) {
    if (state.initialised && state.sourceTaskId == taskId) return;
    state = task == null
        ? TaskFormState.empty()
            .copyWith(initialised: true, sourceTaskId: taskId)
        : TaskFormState(
            title: task.title,
            notes: task.notes,
            category: task.category,
            priority: task.priority,
            dueDate: task.dueDate,
            isSaving: false,
            error: null,
            initialised: true,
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
        ? state.copyWith(clearDueDate: true)
        : state.copyWith(dueDate: value);
  }

  /// Returns true when the task was persisted.
  Future<bool> submit({int? taskId}) async {
    if (!state.canSave) {
      state = state.copyWith(error: 'Give the task a title.');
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

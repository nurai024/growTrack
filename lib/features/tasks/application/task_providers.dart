import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/providers/clock_providers.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/task_repository.dart';

/// Immutable query object so the stream provider caches per filter combination.
class TaskQuery {
  const TaskQuery({this.filter = TaskFilter.all, this.category});

  final TaskFilter filter;
  final TaskCategory? category;

  TaskQuery copyWith({TaskFilter? filter, TaskCategory? category}) =>
      TaskQuery(filter: filter ?? this.filter, category: category);

  @override
  bool operator ==(Object other) =>
      other is TaskQuery &&
      other.filter == filter &&
      other.category == category;

  @override
  int get hashCode => Object.hash(filter, category);
}

final taskListProvider = StreamProvider.family<List<Task>, TaskQuery>(
  (ref, query) => ref
      .watch(taskRepositoryProvider)
      .watchTasks(filter: query.filter, category: query.category),
);

final taskDetailProvider = StreamProvider.family<Task?, int>(
  (ref, id) => ref.watch(taskRepositoryProvider).watchTask(id),
);

final subtasksProvider = StreamProvider.family<List<Task>, int>(
  (ref, parentId) => ref.watch(taskRepositoryProvider).watchSubtasks(parentId),
);

/// Materialises scheduled recurrences once per day and whenever a screen asks
/// for it. Duplicates are impossible thanks to the unique occurrence index.
final taskRecurrenceSweepProvider = FutureProvider<void>((ref) async {
  ref.watch(todayProvider);
  await ref.read(taskRepositoryProvider).ensureRecurrenceWindow();
});

final openTaskCountProvider = StreamProvider<int>(
  (ref) => ref.watch(taskRepositoryProvider).watchOpenCount(),
);

/// Open top-level tasks, used by the planner and the focus timer to associate
/// work with a session.
final openTasksProvider = StreamProvider<List<Task>>(
  (ref) => ref.watch(taskRepositoryProvider).watchOpenTasks(),
);

/// Screen state for the task list: filter + category chips and row actions.
class TaskListState {
  const TaskListState({
    required this.filter,
    required this.category,
    this.busyTaskId,
  });

  final TaskFilter filter;
  final TaskCategory? category;
  final int? busyTaskId;

  TaskListState copyWith({
    TaskFilter? filter,
    TaskCategory? Function()? category,
    int? busyTaskId,
    bool clearBusy = false,
  }) {
    return TaskListState(
      filter: filter ?? this.filter,
      category: category == null ? this.category : category(),
      busyTaskId: clearBusy ? null : (busyTaskId ?? this.busyTaskId),
    );
  }
}

class TaskListController extends Notifier<TaskListState> {
  @override
  TaskListState build() =>
      const TaskListState(filter: TaskFilter.all, category: null);

  void setFilter(TaskFilter filter) => state = state.copyWith(filter: filter);

  void selectCategory(TaskCategory? category) =>
      state = state.copyWith(category: () => category);

  Future<void> toggle(Task task) async {
    state = state.copyWith(busyTaskId: task.id);
    try {
      await ref
          .read(taskRepositoryProvider)
          .toggleCompleted(task.id, !task.isCompleted);
    } on AppException {
      rethrow;
    } finally {
      state = state.copyWith(clearBusy: true);
    }
  }

  Future<void> deleteTask(int id) async {
    state = state.copyWith(busyTaskId: id);
    try {
      await ref.read(taskRepositoryProvider).deleteTask(id);
    } finally {
      state = state.copyWith(clearBusy: true);
    }
  }
}

final taskListControllerProvider =
    NotifierProvider<TaskListController, TaskListState>(TaskListController.new);

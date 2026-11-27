import 'package:drift/drift.dart';

import '../app_database.dart';

import '../../../core/constants/enums.dart';
import '../tables.dart';

part 'task_dao.g.dart';

/// Category/status filter used by the task list.
enum TaskFilter { all, today, upcoming, completed, overdue }

@DriftAccessor(tables: [Tasks])
class TaskDao extends DatabaseAccessor<AppDatabase> with _$TaskDaoMixin {
  TaskDao(super.db);

  /// Reactive stream of the task list, ordered so unfinished tasks with the
  /// nearest deadline come first. The UI never refreshes manually.
  Stream<List<Task>> watchTasks({
    TaskFilter filter = TaskFilter.all,
    TaskCategory? category,
  }) {
    final query = select(tasks);
    final today = _today();

    switch (filter) {
      case TaskFilter.all:
        break;
      case TaskFilter.today:
        query.where(
          (t) =>
              t.isCompleted.equals(false) &
              t.dueDate.isNotNull() &
              t.dueDate.isBiggerOrEqualValue(today) &
              t.dueDate.isSmallerThanValue(today.add(const Duration(days: 1))),
        );
      case TaskFilter.upcoming:
        query.where(
          (t) =>
              t.isCompleted.equals(false) &
              t.dueDate.isNotNull() &
              t.dueDate.isBiggerOrEqualValue(today),
        );
      case TaskFilter.overdue:
        query.where(
          (t) =>
              t.isCompleted.equals(false) &
              t.dueDate.isNotNull() &
              t.dueDate.isSmallerThanValue(today),
        );
      case TaskFilter.completed:
        query.where((t) => t.isCompleted.equals(true));
    }

    if (category != null) {
      query.where((t) => t.category.equalsValue(category));
    }

    query.orderBy([
      (t) => OrderingTerm(expression: t.isCompleted, mode: OrderingMode.asc),
      (t) => OrderingTerm(
        expression: t.dueDate,
        mode: OrderingMode.asc,
        nulls: NullsOrder.last,
      ),
      (t) => OrderingTerm(expression: t.priority, mode: OrderingMode.desc),
    ]);

    return query.watch();
  }

  Stream<Task?> watchTask(int id) =>
      (select(tasks)..where((t) => t.id.equals(id))).watchSingleOrNull();

  Future<Task?> findTask(int id) =>
      (select(tasks)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> createTask(TasksCompanion entry) => into(tasks).insert(entry);

  /// Partial update by primary key. Using `write` instead of `replace` means
  /// unchanged columns (such as createdAt) are left untouched.
  Future<bool> updateTask(TasksCompanion entry) async {
    if (!entry.id.present) return false;
    final updated = await (update(
      tasks,
    )..where((t) => t.id.equals(entry.id.value))).write(entry);
    return updated > 0;
  }

  Future<int> deleteTask(int id) =>
      (delete(tasks)..where((t) => t.id.equals(id))).go();

  Future<void> setCompleted(int id, bool completed) async {
    final now = DateTime.now();
    await (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        isCompleted: Value(completed),
        completedAt: Value(completed ? now : null),
        updatedAt: Value(now),
      ),
    );
  }

  /// Tasks due within the next [days] days that are still open, used by the
  /// background reminder.
  Future<List<Task>> openTasksDueWithin(int days) {
    final today = _today();
    final limit = today.add(Duration(days: days));
    return (select(tasks)
          ..where(
            (t) =>
                t.isCompleted.equals(false) &
                t.dueDate.isNotNull() &
                t.dueDate.isSmallerThanValue(limit),
          )
          ..orderBy([(t) => OrderingTerm(expression: t.dueDate)]))
        .get();
  }

  Stream<List<Task>> watchTasksCompletedBetween(DateTime from, DateTime to) {
    return (select(tasks)
          ..where(
            (t) =>
                t.isCompleted.equals(true) &
                t.completedAt.isBiggerOrEqualValue(from) &
                t.completedAt.isSmallerThanValue(to),
          )
          ..orderBy([(t) => OrderingTerm(expression: t.completedAt)]))
        .watch();
  }

  Stream<List<Task>> watchTasksDueOn(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    return (select(tasks)
          ..where(
            (t) =>
                t.dueDate.isNotNull() &
                t.dueDate.isBiggerOrEqualValue(start) &
                t.dueDate.isSmallerThanValue(end),
          )
          ..orderBy([(t) => OrderingTerm(expression: t.priority)]))
        .watch();
  }

  Stream<int> watchOpenTaskCount() {
    final count = tasks.id.count();
    final query = selectOnly(tasks)
      ..addColumns([count])
      ..where(tasks.isCompleted.equals(false));
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }
}

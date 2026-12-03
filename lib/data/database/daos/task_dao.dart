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
  /// Live tasks only. Subtasks are shown inside their parent and skipped
  /// occurrences never appear in normal lists.
  Stream<List<Task>> watchTasks({
    TaskFilter filter = TaskFilter.all,
    TaskCategory? category,
  }) {
    final query = select(tasks);
    final today = _today();
    query.where(
      (t) =>
          t.deletedAt.isNull() &
          t.parentTaskId.isNull() &
          t.isSkipped.equals(false),
    );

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

  Stream<Task?> watchTask(int id) => (select(
    tasks,
  )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).watchSingleOrNull();

  Future<Task?> findTask(int id) => (select(
    tasks,
  )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();

  /// Subtasks in their manual order. Deleted subtasks are hidden; completed
  /// ones stay visible until the parent is completed or the user removes them.
  Stream<List<Task>> watchSubtasks(int parentId) {
    return (select(tasks)
          ..where(
            (t) =>
                t.parentTaskId.equals(parentId) &
                t.deletedAt.isNull() &
                t.isSkipped.equals(false),
          )
          ..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.id),
          ]))
        .watch();
  }

  Future<int> maxSubtaskSortOrder(int parentId) async {
    final maxOrder = tasks.sortOrder.max();
    final query = selectOnly(tasks)
      ..addColumns([maxOrder])
      ..where(tasks.parentTaskId.equals(parentId));
    final row = await query.getSingle();
    return row.read(maxOrder) ?? -1;
  }

  Future<void> setSubtaskOrder(int id, int order) async {
    await (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(sortOrder: Value(order), updatedAt: Value(DateTime.now())),
    );
  }

  /// Applies a new manual order in one transaction, so a crash cannot leave
  /// half the subtasks renumbered.
  Future<void> applySubtaskOrder(int parentId, List<int> orderedIds) async {
    final now = DateTime.now();
    await transaction(() async {
      for (var index = 0; index < orderedIds.length; index++) {
        await (update(tasks)..where(
              (t) =>
                  t.id.equals(orderedIds[index]) &
                  t.parentTaskId.equals(parentId),
            ))
            .write(
              TasksCompanion(sortOrder: Value(index), updatedAt: Value(now)),
            );
      }
    });
  }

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

  Future<void> setSkipped(int id, bool skipped) async {
    await (update(tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        isSkipped: Value(skipped),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Soft-deletes a task and its direct subtasks in one transaction so the
  /// relationship survives until the pair is restored or purged.
  Future<void> softDeleteTree(int id) async {
    final now = DateTime.now();
    await transaction(() async {
      await (update(tasks)
            ..where((t) => t.id.equals(id) | t.parentTaskId.equals(id)))
          .write(TasksCompanion(deletedAt: Value(now), updatedAt: Value(now)));
    });
  }

  /// Restores a soft-deleted task together with its subtasks.
  Future<void> restoreTree(int id) async {
    final now = DateTime.now();
    await transaction(() async {
      await (update(
        tasks,
      )..where((t) => t.id.equals(id) | t.parentTaskId.equals(id))).write(
        TasksCompanion(deletedAt: const Value(null), updatedAt: Value(now)),
      );
    });
  }

  /// Open tasks with an individual reminder, used by the notification planner.
  Future<List<Task>> tasksWithReminders() {
    return (select(tasks)..where(
          (t) =>
              t.isCompleted.equals(false) &
              t.isSkipped.equals(false) &
              t.deletedAt.isNull() &
              t.parentTaskId.isNull() &
              t.dueDate.isNotNull() &
              t.reminderMinutes.isBiggerOrEqualValue(0),
        ))
        .get();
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
                t.isSkipped.equals(false) &
                t.deletedAt.isNull() &
                t.parentTaskId.isNull() &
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
                t.deletedAt.isNull() &
                t.parentTaskId.isNull() &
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
                t.deletedAt.isNull() &
                t.parentTaskId.isNull() &
                t.isSkipped.equals(false) &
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
      ..where(
        tasks.isCompleted.equals(false) &
            tasks.deletedAt.isNull() &
            tasks.parentTaskId.isNull() &
            tasks.isSkipped.equals(false),
      );
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }

  /// Open top-level tasks used by the planner's "schedule this" list.
  Stream<List<Task>> watchOpenTasks() {
    return (select(tasks)
          ..where(
            (t) =>
                t.isCompleted.equals(false) &
                t.deletedAt.isNull() &
                t.parentTaskId.isNull() &
                t.isSkipped.equals(false),
          )
          ..orderBy([
            (t) => OrderingTerm(
              expression: t.dueDate,
              mode: OrderingMode.asc,
              nulls: NullsOrder.last,
            ),
            (t) =>
                OrderingTerm(expression: t.priority, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  /// Series anchors that still generate future occurrences.
  Future<List<Task>> scheduledSeriesAnchors() {
    return (select(tasks)..where(
          (t) =>
              t.deletedAt.isNull() &
              t.parentTaskId.isNull() &
              t.recurrenceSourceId.isNull() &
              t.recurrenceKind.equalsValue(RecurrenceKind.none).not() &
              t.recurrenceMode.equalsValue(RecurrenceMode.scheduled),
        ))
        .get();
  }

  Future<Set<DateTime>> occurrenceDates(int sourceId) async {
    final rows = await (select(
      tasks,
    )..where((t) => t.recurrenceSourceId.equals(sourceId))).get();
    return rows
        .where((task) => task.dueDate != null)
        .map((task) => _day(task.dueDate!))
        .toSet();
  }

  /// Inserts a generated occurrence, ignoring a duplicate (the partial unique
  /// index guarantees one row per source/day even under concurrent sweeps).
  Future<int> insertOccurrence(TasksCompanion entry) =>
      into(tasks).insert(entry, mode: InsertMode.insertOrIgnore);

  /// Removes future, unfinished, non-overridden occurrences before a series
  /// edit regenerates them. Completed history is never deleted.
  Future<int> deleteFutureOccurrences({
    required int sourceId,
    required DateTime from,
  }) {
    return (delete(tasks)..where(
          (t) =>
              t.recurrenceSourceId.equals(sourceId) &
              t.isCompleted.equals(false) &
              t.isRecurrenceOverride.equals(false) &
              t.dueDate.isBiggerOrEqualValue(_day(from)),
        ))
        .go();
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

import 'package:drift/drift.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/app_date.dart';
import '../../domain/recurrence.dart';
import '../database/app_database.dart';
import '../database/daos/task_dao.dart';

export '../database/daos/task_dao.dart' show TaskFilter;

/// All task persistence goes through this repository. Screens and notifiers
/// never touch the DAO or SQL directly.
class TaskRepository {
  TaskRepository(this._dao);

  final TaskDao _dao;

  /// How far ahead scheduled recurrences are materialised. A bounded window
  /// keeps the database small while still showing future work even when earlier
  /// occurrences were never completed.
  static const int recurrenceWindowDays = 60;

  /// Upper bound for a single "this and future" edit.
  static const int maxOccurrencesPerSeries = 400;

  Stream<List<Task>> watchTasks({
    TaskFilter filter = TaskFilter.all,
    TaskCategory? category,
  }) => _dao.watchTasks(filter: filter, category: category);

  Stream<Task?> watchTask(int id) => _dao.watchTask(id);

  Stream<List<Task>> watchSubtasks(int parentId) =>
      _dao.watchSubtasks(parentId);

  Stream<List<Task>> watchOpenTasks() => _dao.watchOpenTasks();

  Future<Task?> findById(int id) => _dao.findTask(id);

  Future<List<Task>> openTasksDueWithin(int days) =>
      _dao.openTasksDueWithin(days);

  Stream<List<Task>> watchCompletedBetween(DateTime from, DateTime to) =>
      _dao.watchTasksCompletedBetween(from, to);

  Stream<List<Task>> watchDueOn(DateTime day) => _dao.watchTasksDueOn(day);

  Stream<int> watchOpenCount() => _dao.watchOpenTaskCount();

  Future<int> createTask({
    required String title,
    required TaskCategory category,
    required TaskPriority priority,
    String notes = '',
    DateTime? dueDate,
    int? estimatedMinutes,
    int? parentTaskId,
    int? reminderMinutes,
    RecurrenceRule recurrence = RecurrenceRule.none,
  }) async {
    final cleanTitle = _validTitle(title);
    _validateEstimate(estimatedMinutes);
    final hasRecurrence = recurrence.isRecurring;
    final due = dueDate == null
        ? (hasRecurrence ? AppDate.today() : null)
        : AppDate.dateOnly(dueDate);
    _validateRecurrence(recurrence, due);

    final now = DateTime.now();
    final id = await _dao.createTask(
      TasksCompanion.insert(
        title: cleanTitle,
        notes: Value(notes.trim()),
        category: category,
        priority: priority,
        dueDate: Value(due),
        estimatedMinutes: Value(estimatedMinutes),
        parentTaskId: Value(parentTaskId),
        reminderMinutes: Value(reminderMinutes ?? -1),
        recurrenceKind: Value(recurrence.kind),
        recurrenceInterval: Value(recurrence.safeInterval),
        recurrenceWeekdays: Value(recurrence.weekdays),
        recurrenceEndDate: Value(
          recurrence.endDate == null
              ? null
              : AppDate.dateOnly(recurrence.endDate!),
        ),
        recurrenceMode: Value(recurrence.mode),
        recurrenceAnchorDate: Value(hasRecurrence ? due : null),
        createdAt: now,
        updatedAt: now,
      ),
    );

    if (hasRecurrence && recurrence.generatesAhead && parentTaskId == null) {
      final anchor = (await _dao.findTask(id))!;
      await _generateForAnchor(anchor);
    }
    return id;
  }

  /// Updates a task. When [applyToSeries] is true, a recurring task's future
  /// occurrences are regenerated; otherwise only this occurrence changes and is
  /// flagged as an override so a later sweep won't duplicate it.
  Future<void> updateTask({
    required int id,
    required String title,
    required TaskCategory category,
    required TaskPriority priority,
    String notes = '',
    DateTime? dueDate,
    int? estimatedMinutes,
    int? reminderMinutes,
    RecurrenceRule? recurrence,
    bool applyToSeries = false,
  }) async {
    final cleanTitle = _validTitle(title);
    _validateEstimate(estimatedMinutes);
    final existing = await _dao.findTask(id);
    if (existing == null) {
      throw const NotFoundException('That task no longer exists.');
    }

    // Enabling recurrence on an undated task must still create a real series,
    // so anchor it to today exactly like createTask does.
    final hasRecurrence = recurrence?.isRecurring ?? false;
    final resolvedDue = dueDate != null
        ? _day(dueDate)
        : (hasRecurrence ? AppDate.today() : null);
    _validateRecurrence(recurrence, resolvedDue);
    final updates = TasksCompanion(
      title: Value(cleanTitle),
      notes: Value(notes.trim()),
      category: Value(category),
      priority: Value(priority),
      dueDate: Value(resolvedDue),
      estimatedMinutes: Value(estimatedMinutes),
      reminderMinutes: Value(
        resolvedDue == null ? -1 : (reminderMinutes ?? -1),
      ),
      updatedAt: Value(DateTime.now()),
      recurrenceKind: recurrence == null
          ? const Value.absent()
          : Value(recurrence.kind),
      recurrenceInterval: recurrence == null
          ? const Value.absent()
          : Value(recurrence.safeInterval),
      recurrenceWeekdays: recurrence == null
          ? const Value.absent()
          : Value(recurrence.weekdays),
      recurrenceEndDate: recurrence == null
          ? const Value.absent()
          : Value(
              recurrence.endDate == null
                  ? null
                  : AppDate.dateOnly(recurrence.endDate!),
            ),
      recurrenceMode: recurrence == null
          ? const Value.absent()
          : Value(recurrence.mode),
      recurrenceAnchorDate: recurrence == null
          ? const Value.absent()
          : Value(hasRecurrence ? resolvedDue : null),
    );

    if (!applyToSeries) {
      await _dao.updateTask(
        updates.copyWith(
          id: Value(id),
          isRecurrenceOverride: existing.recurrenceSourceId == null
              ? const Value.absent()
              : const Value(true),
        ),
      );
      return;
    }

    if (existing.recurrenceSourceId == null) {
      // Editing the anchor itself.
      await _dao.updateTask(updates.copyWith(id: Value(id)));
      final anchor = (await _dao.findTask(id))!;
      await _applySeriesEdit(anchor);
      return;
    }

    // Editing an occurrence with "this and future": apply the fields to the
    // anchor, then rebuild the tail of the series.
    final anchorId = existing.recurrenceSourceId!;
    final anchor = await _dao.findTask(anchorId);
    if (anchor == null) {
      await _dao.updateTask(updates.copyWith(id: Value(id)));
      return;
    }
    final splitDate = existing.dueDate ?? AppDate.today();
    await _dao.updateTask(updates.copyWith(id: Value(anchorId)));
    await _dao.deleteFutureOccurrences(sourceId: anchorId, from: splitDate);
    final updatedAnchor = (await _dao.findTask(anchorId))!;
    await _generateForAnchor(updatedAnchor);
  }

  Future<void> toggleCompleted(int id, bool isCompleted) async {
    final task = await _dao.findTask(id);
    if (task == null) {
      throw const NotFoundException('That task no longer exists.');
    }
    await _dao.setCompleted(id, isCompleted);
    if (!isCompleted) return;
    await _createAfterCompletionOccurrence(task);
  }

  Future<void> skipOccurrence(int id) async {
    await _dao.setSkipped(id, true);
  }

  Future<void> unskipOccurrence(int id) async {
    await _dao.setSkipped(id, false);
  }

  /// Soft deletion keeps subtasks recoverable with their parent.
  Future<void> deleteTask(int id) => _dao.softDeleteTree(id);

  /// Restores a task and its subtasks from Recently Deleted.
  Future<void> restoreTask(int id) => _dao.restoreTree(id);

  Future<int> addSubtask({
    required int parentId,
    required String title,
    int? estimatedMinutes,
  }) async {
    final parent = await _dao.findTask(parentId);
    if (parent == null) {
      throw const NotFoundException('That task no longer exists.');
    }
    if (parent.parentTaskId != null) {
      throw const ValidationException('Subtasks cannot be nested further.');
    }
    _validateEstimate(estimatedMinutes);
    final order = await _dao.maxSubtaskSortOrder(parentId) + 1;
    final now = DateTime.now();
    return _dao.createTask(
      TasksCompanion.insert(
        title: _validTitle(title),
        notes: const Value(''),
        category: parent.category,
        priority: parent.priority,
        dueDate: Value(parent.dueDate),
        estimatedMinutes: Value(estimatedMinutes),
        parentTaskId: Value(parentId),
        sortOrder: Value(order),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> renameSubtask(int id, String title) async {
    await _dao.updateTask(
      TasksCompanion(
        id: Value(id),
        title: Value(_validTitle(title)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> toggleSubtask(int id, bool isCompleted) async {
    await _dao.setCompleted(id, isCompleted);
  }

  Future<void> deleteSubtask(int id) => _dao.softDeleteTree(id);

  Future<void> reorderSubtasks(int parentId, List<int> orderedIds) =>
      _dao.applySubtaskOrder(parentId, orderedIds);

  /// Materialises scheduled occurrences for every active series. Safe to call
  /// repeatedly: duplicates are ignored by a partial unique index, so a missed
  /// day or a crash can never create two rows for the same date.
  Future<void> ensureRecurrenceWindow({DateTime? from, DateTime? to}) async {
    final start = AppDate.dateOnly(from ?? AppDate.today());
    final end = AppDate.dateOnly(
      to ?? AppDate.addDays(start, recurrenceWindowDays),
    );
    final anchors = await _dao.scheduledSeriesAnchors();
    for (final anchor in anchors) {
      await _generateForAnchor(anchor, from: start, to: end);
    }
  }

  Future<void> _applySeriesEdit(Task anchor) async {
    final recurrence = _ruleOf(anchor);
    if (!recurrence.isRecurring) {
      // Turning recurrence off leaves the existing occurrences in place; they
      // are real tasks, so silently deleting them would lose user data.
      return;
    }
    if (!recurrence.generatesAhead) return;
    final from = AppDate.dateOnly(anchor.dueDate ?? AppDate.today());
    await _dao.deleteFutureOccurrences(sourceId: anchor.id, from: from);
    await _generateForAnchor(anchor);
  }

  Future<void> _generateForAnchor(
    Task anchor, {
    DateTime? from,
    DateTime? to,
  }) async {
    if (anchor.recurrenceSourceId != null) return;
    final rule = _ruleOf(anchor);
    if (!rule.generatesAhead) return;

    final anchorDate = AppDate.dateOnly(
      anchor.recurrenceAnchorDate ?? anchor.dueDate ?? anchor.createdAt,
    );
    final start = AppDate.dateOnly(from ?? AppDate.today());
    final end = AppDate.dateOnly(
      to ?? AppDate.addDays(start, recurrenceWindowDays),
    );
    final dates = rule.occurrences(anchor: anchorDate, from: start, to: end);
    final now = DateTime.now();

    for (final date in dates) {
      if (anchor.dueDate != null && AppDate.isSameDay(date, anchor.dueDate!)) {
        continue;
      }
      await _dao.insertOccurrence(
        TasksCompanion.insert(
          title: anchor.title,
          notes: Value(anchor.notes),
          category: anchor.category,
          priority: anchor.priority,
          dueDate: Value(date),
          estimatedMinutes: Value(anchor.estimatedMinutes),
          reminderMinutes: Value(anchor.reminderMinutes),
          recurrenceKind: Value(anchor.recurrenceKind),
          recurrenceInterval: Value(anchor.recurrenceInterval),
          recurrenceWeekdays: Value(anchor.recurrenceWeekdays),
          recurrenceEndDate: Value(anchor.recurrenceEndDate),
          recurrenceMode: Value(anchor.recurrenceMode),
          recurrenceSourceId: Value(anchor.id),
          recurrenceAnchorDate: Value(anchorDate),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }

  Future<void> _createAfterCompletionOccurrence(Task task) async {
    final rule = _ruleOf(task);
    if (!rule.repeatsAfterCompletion) return;

    final anchorId = task.recurrenceSourceId ?? task.id;
    final anchorDate = AppDate.dateOnly(
      task.recurrenceAnchorDate ?? task.dueDate ?? AppDate.today(),
    );
    final base = task.dueDate != null && task.dueDate!.isAfter(AppDate.today())
        ? task.dueDate!
        : AppDate.today();
    final next = rule.nextAfter(base, anchor: anchorDate);
    if (next == null) return;

    final now = DateTime.now();
    await _dao.insertOccurrence(
      TasksCompanion.insert(
        title: task.title,
        notes: Value(task.notes),
        category: task.category,
        priority: task.priority,
        dueDate: Value(next),
        estimatedMinutes: Value(task.estimatedMinutes),
        reminderMinutes: Value(task.reminderMinutes),
        recurrenceKind: Value(task.recurrenceKind),
        recurrenceInterval: Value(task.recurrenceInterval),
        recurrenceWeekdays: Value(task.recurrenceWeekdays),
        recurrenceEndDate: Value(task.recurrenceEndDate),
        recurrenceMode: Value(task.recurrenceMode),
        recurrenceSourceId: Value(anchorId),
        recurrenceAnchorDate: Value(anchorDate),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  RecurrenceRule _ruleOf(Task task) => RecurrenceRule.fromColumns(
    kind: task.recurrenceKind,
    interval: task.recurrenceInterval,
    weekdays: task.recurrenceWeekdays,
    endDate: task.recurrenceEndDate,
    mode: task.recurrenceMode,
  );

  static String _validTitle(String title) {
    final clean = title.trim();
    if (clean.isEmpty) {
      throw const ValidationException('Give the task a title.');
    }
    if (clean.length > 160) {
      throw const ValidationException('Keep the title under 160 characters.');
    }
    return clean;
  }

  static void _validateEstimate(int? minutes) {
    if (minutes == null) return;
    if (minutes < 1 || minutes > 720) {
      throw const ValidationException(
        'Estimated duration must be between 1 and 720 minutes.',
      );
    }
  }

  static void _validateRecurrence(RecurrenceRule? rule, DateTime? due) {
    if (rule == null || !rule.isRecurring) return;
    if (rule.interval < 1 || rule.interval > 365) {
      throw const ValidationException('Repeat interval must be 1 to 365.');
    }
    if (rule.weekdays < 0 || rule.weekdays > 127) {
      throw const ValidationException('Choose valid weekdays.');
    }
    if (rule.kind == RecurrenceKind.custom && rule.weekdays == 0) {
      throw const ValidationException('Pick at least one weekday.');
    }
    if (rule.endDate != null && due != null) {
      if (AppDate.dateOnly(rule.endDate!).isBefore(AppDate.dateOnly(due))) {
        throw const ValidationException(
          'The repeat end date cannot be before the task date.',
        );
      }
    }
  }

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

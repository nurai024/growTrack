import 'package:drift/drift.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_exception.dart';
import '../database/app_database.dart';
import '../database/daos/task_dao.dart';

export '../database/daos/task_dao.dart' show TaskFilter;

/// All task persistence goes through this repository. Screens and notifiers
/// never touch the DAO or SQL directly.
class TaskRepository {
  TaskRepository(this._dao);

  final TaskDao _dao;

  Stream<List<Task>> watchTasks({
    TaskFilter filter = TaskFilter.all,
    TaskCategory? category,
  }) =>
      _dao.watchTasks(filter: filter, category: category);

  Stream<Task?> watchTask(int id) => _dao.watchTask(id);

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
  }) {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw const ValidationException('Give the task a title.');
    }
    if (cleanTitle.length > 160) {
      throw const ValidationException('Keep the title under 160 characters.');
    }
    final now = DateTime.now();
    return _dao.createTask(
      TasksCompanion.insert(
        title: cleanTitle,
        notes: Value(notes.trim()),
        category: category,
        priority: priority,
        dueDate: Value(dueDate == null ? null : _day(dueDate)),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> updateTask({
    required int id,
    required String title,
    required TaskCategory category,
    required TaskPriority priority,
    String notes = '',
    DateTime? dueDate,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw const ValidationException('Give the task a title.');
    }
    final updated = await _dao.updateTask(
      TasksCompanion(
        id: Value(id),
        title: Value(cleanTitle),
        notes: Value(notes.trim()),
        category: Value(category),
        priority: Value(priority),
        dueDate: Value(dueDate == null ? null : _day(dueDate)),
        updatedAt: Value(DateTime.now()),
      ),
    );
    if (!updated) {
      throw const NotFoundException('That task no longer exists.');
    }
  }

  Future<void> toggleCompleted(int id, bool isCompleted) =>
      _dao.setCompleted(id, isCompleted);

  Future<void> deleteTask(int id) => _dao.deleteTask(id);

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

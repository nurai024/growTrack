import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/habit_repository.dart';
import 'package:growtrack/data/repositories/journal_repository.dart';
import 'package:growtrack/data/repositories/long_term_goal_repository.dart';
import 'package:growtrack/data/repositories/task_repository.dart';
import 'package:growtrack/data/repositories/trash_repository.dart';
import 'package:growtrack/domain/trash.dart';

void main() {
  late AppDatabase database;
  late TrashRepository trash;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    trash = TrashRepository(database.trashDao);
  });

  tearDown(() => database.close());

  Future<int> createTask(String title) => TaskRepository(database.taskDao)
      .createTask(
        title: title,
        category: TaskCategory.work,
        priority: TaskPriority.medium,
      );

  Future<int> createHabit(String title) =>
      HabitRepository(database.habitDao).createHabit(
        title: title,
        scheduleKind: HabitScheduleKind.daily,
        weekdays: 127,
        kind: HabitKind.checkbox,
      );

  test('lists every soft-deletable type with its deletion time', () async {
    final taskId = await createTask('Old task');
    final habitId = await createHabit('Old habit');
    final journalId = await JournalRepository(database.journalDao).saveEntry(
      JournalDraft(date: DateTime(2026, 12, 4), bestMoment: 'Old journal'),
    );
    final goals = LongTermGoalRepository(database.longTermGoalDao);
    final goalId = await goals.createGoal(
      title: 'Old goal',
      category: GoalCategory.personal,
    );
    final liveGoalId = await goals.createGoal(
      title: 'Live goal',
      category: GoalCategory.personal,
    );
    final milestoneId = await goals.addMilestone(
      goalId: liveGoalId,
      title: 'Old milestone',
    );

    await TaskRepository(database.taskDao).deleteTask(taskId);
    await HabitRepository(database.habitDao).deleteHabit(habitId);
    await JournalRepository(database.journalDao).deleteEntry(journalId);
    await goals.deleteMilestone(milestoneId);
    await goals.deleteGoal(goalId);

    final entries = await trash.load();
    expect(entries, hasLength(5));
    expect(
      entries.map((entry) => entry.category).toSet(),
      TrashCategory.values.toSet(),
    );
    expect(entries.every((entry) => entry.daysRemaining >= 29), isTrue);
    expect(
      entries.firstWhere((entry) => entry.category == TrashCategory.task).subtitle,
      'Task',
    );
  });

  test('restores each type back into its normal list', () async {
    final taskId = await createTask('Restore me');
    final habitId = await createHabit('Restore habit');
    final goals = LongTermGoalRepository(database.longTermGoalDao);
    final goalId = await goals.createGoal(
      title: 'Restore goal',
      category: GoalCategory.personal,
    );
    final liveGoalId = await goals.createGoal(
      title: 'Live goal',
      category: GoalCategory.personal,
    );
    final milestoneId = await goals.addMilestone(
      goalId: liveGoalId,
      title: 'Restore milestone',
    );

    await TaskRepository(database.taskDao).deleteTask(taskId);
    await HabitRepository(database.habitDao).deleteHabit(habitId);
    await goals.deleteMilestone(milestoneId);
    await goals.deleteGoal(goalId);

    for (final entry in await trash.load()) {
      await trash.restore(entry);
    }

    expect(await database.taskDao.findTask(taskId), isNotNull);
    expect(await database.habitDao.findHabit(habitId), isNotNull);
    final goal = await database.longTermGoalDao.findGoal(goalId);
    expect(goal, isNotNull);
    final milestones = await database.longTermGoalDao.milestonesOf(liveGoalId);
    expect(milestones.map((row) => row.id), contains(milestoneId));
    expect(await trash.load(), isEmpty);
  });

  test('a deleted parent task restores its subtasks as one entry', () async {
    final repository = TaskRepository(database.taskDao);
    final parentId = await createTask('Parent');
    await repository.addSubtask(parentId: parentId, title: 'Child');

    await repository.deleteTask(parentId);

    final entries = await trash.load();
    expect(entries, hasLength(1));
    expect(entries.single.subtitle, 'Task with 1 subtask');

    await trash.restore(entries.single);
    final subtasks = await database.taskDao.watchSubtasks(parentId).first;
    expect(subtasks.single.title, 'Child');
  });

  test('permanent deletion removes the task tree for good', () async {
    final repository = TaskRepository(database.taskDao);
    final parentId = await createTask('Parent');
    await repository.addSubtask(parentId: parentId, title: 'Child');
    await repository.deleteTask(parentId);

    final entry = (await trash.load()).single;
    await trash.deletePermanently(entry);

    final rows = await database
        .customSelect('SELECT COUNT(*) AS count FROM tasks')
        .getSingle();
    expect(rows.read<int>('count'), 0);
    expect(await trash.load(), isEmpty);
  });

  test('cleanup purges only entries older than 30 days', () async {
    final oldTask = await createTask('Old');
    final freshTask = await createTask('Fresh');
    await TaskRepository(database.taskDao).deleteTask(oldTask);
    await TaskRepository(database.taskDao).deleteTask(freshTask);

    final cutoff = DateTime.now().subtract(const Duration(days: 31));
    await (database.update(database.tasks)
          ..where((t) => t.id.equals(oldTask)))
        .write(TasksCompanion(deletedAt: Value(cutoff)));

    final purged = await trash.cleanupExpired();

    expect(purged, 1);
    expect(await database.taskDao.findTask(oldTask), isNull);
    final remaining = await database
        .customSelect('SELECT title FROM tasks')
        .get();
    expect(remaining.map((row) => row.read<String>('title')), ['Fresh']);
  });

  test('the retention window is exactly 30 days', () {
    final entry = TrashEntry(
      category: TrashCategory.task,
      id: 1,
      title: 'Task',
      deletedAt: DateTime(2026, 12, 1),
    );
    expect(entry.expiresAt, DateTime(2026, 12, 31));
  });
}

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/core/utils/app_date.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/task_repository.dart';
import 'package:growtrack/domain/recurrence.dart';

void main() {
  late AppDatabase database;
  late TaskRepository repository;
  final today = AppDate.today();

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = TaskRepository(database.taskDao);
  });

  tearDown(() async => database.close());

  Future<int> createDaily({
    RecurrenceMode mode = RecurrenceMode.scheduled,
    int endAfterDays = 2,
  }) {
    return repository.createTask(
      title: 'Daily review',
      category: TaskCategory.study,
      priority: TaskPriority.medium,
      dueDate: today,
      recurrence: RecurrenceRule(
        kind: RecurrenceKind.daily,
        mode: mode,
        endDate: AppDate.addDays(today, endAfterDays),
      ),
    );
  }

  group('scheduled recurrence', () {
    test(
      'materialises future occurrences even when the first is open',
      () async {
        await createDaily();
        final tasks = await repository.watchTasks().first;

        expect(tasks, hasLength(3));
        expect(tasks.every((task) => !task.isCompleted), isTrue);
        expect(tasks.map((task) => task.dueDate).toSet(), {
          today,
          AppDate.addDays(today, 1),
          AppDate.addDays(today, 2),
        });
      },
    );

    test('a repeated sweep never duplicates an occurrence', () async {
      await createDaily();
      await repository.ensureRecurrenceWindow();
      await repository.ensureRecurrenceWindow();

      final tasks = await repository.watchTasks().first;
      expect(tasks, hasLength(3));
      expect(tasks.map((task) => task.dueDate).toSet(), hasLength(3));
    });

    test(
      'turning on recurrence for an undated task anchors it today',
      () async {
        final id = await repository.createTask(
          title: 'Undated task',
          category: TaskCategory.study,
          priority: TaskPriority.medium,
        );

        await repository.updateTask(
          id: id,
          title: 'Undated task',
          category: TaskCategory.study,
          priority: TaskPriority.medium,
          recurrence: RecurrenceRule(
            kind: RecurrenceKind.daily,
            endDate: AppDate.addDays(today, 1),
          ),
          applyToSeries: true,
        );

        final tasks = await repository.watchTasks().first;
        final anchor = tasks.firstWhere((task) => task.id == id);
        expect(anchor.dueDate, today);
        expect(tasks.map((task) => task.dueDate).toSet(), {
          today,
          AppDate.addDays(today, 1),
        });
      },
    );

    test('skipping one occurrence hides only that date', () async {
      await createDaily();
      final before = await repository.watchTasks().first;
      final tomorrow = before.firstWhere(
        (task) => AppDate.isSameDay(task.dueDate!, AppDate.addDays(today, 1)),
      );

      await repository.skipOccurrence(tomorrow.id);
      final afterSkip = await repository.watchTasks().first;
      expect(afterSkip, hasLength(2));
      expect(afterSkip.any((task) => task.id == tomorrow.id), isFalse);

      await repository.unskipOccurrence(tomorrow.id);
      expect(await repository.watchTasks().first, hasLength(3));
    });

    test('editing a single occurrence does not regenerate over it', () async {
      await createDaily();
      final tasks = await repository.watchTasks().first;
      final occurrence = tasks.firstWhere(
        (task) => !AppDate.isSameDay(task.dueDate!, today),
      );

      await repository.updateTask(
        id: occurrence.id,
        title: 'Only this one',
        category: TaskCategory.work,
        priority: TaskPriority.high,
        dueDate: occurrence.dueDate,
        applyToSeries: false,
      );
      await repository.ensureRecurrenceWindow();

      final updated = await repository.watchTasks().first;
      expect(updated, hasLength(3));
      final changed = updated.firstWhere((task) => task.id == occurrence.id);
      expect(changed.title, 'Only this one');
      expect(changed.isRecurrenceOverride, isTrue);
    });

    test(
      'editing the series rebuilds future uncompleted occurrences',
      () async {
        await createDaily(endAfterDays: 5);
        final tasks = await repository.watchTasks().first;
        final completedOccurrence = tasks.firstWhere(
          (task) => AppDate.isSameDay(task.dueDate!, AppDate.addDays(today, 2)),
        );
        await repository.toggleCompleted(completedOccurrence.id, true);

        final anchor = tasks.firstWhere(
          (task) => task.recurrenceSourceId == null,
        );
        await repository.updateTask(
          id: anchor.id,
          title: 'Renamed series',
          category: TaskCategory.study,
          priority: TaskPriority.medium,
          dueDate: anchor.dueDate,
          recurrence: const RecurrenceRule(kind: RecurrenceKind.daily),
          applyToSeries: true,
        );

        final updated = await repository.watchTasks().first;
        final history = updated.firstWhere(
          (task) => task.id == completedOccurrence.id,
        );
        final future = updated.where(
          (task) =>
              !task.isCompleted && !AppDate.isSameDay(task.dueDate!, today),
        );

        // Completed history keeps its original title and is never deleted.
        expect(history.title, 'Daily review');
        expect(future, isNotEmpty);
        expect(future.every((task) => task.title == 'Renamed series'), isTrue);
        // One row per calendar day, no duplicates.
        expect(
          updated.map((task) => AppDate.isoDay(task.dueDate!)).toSet(),
          hasLength(updated.length),
        );
      },
    );
  });

  group('repeat after completion', () {
    test('creates nothing ahead of time and one successor on completion', () async {
      final id = await createDaily(
        mode: RecurrenceMode.afterCompletion,
        endAfterDays: 10,
      );
      expect(await repository.watchTasks().first, hasLength(1));

      await repository.toggleCompleted(id, true);
      final after = await repository.watchTasks().first;
      expect(after, hasLength(2));
      final next = after.firstWhere((task) => task.id != id);
      expect(next.dueDate, AppDate.addDays(today, 1));
      expect(next.recurrenceSourceId, id);

      // Re-opening and completing again must not create a second successor for
      // the same date.
      await repository.toggleCompleted(id, false);
      await repository.toggleCompleted(id, true);
      expect(await repository.watchTasks().first, hasLength(2));
    });
  });

  group('subtasks', () {
    Future<int> parent() => repository.createTask(
      title: 'Ship feature',
      category: TaskCategory.work,
      priority: TaskPriority.high,
    );

    test('are ordered, counted and completed independently', () async {
      final parentId = await parent();
      final first = await repository.addSubtask(
        parentId: parentId,
        title: 'Write code',
      );
      final second = await repository.addSubtask(
        parentId: parentId,
        title: 'Write tests',
      );

      var subtasks = await repository.watchSubtasks(parentId).first;
      expect(subtasks.map((task) => task.title), ['Write code', 'Write tests']);
      expect(subtasks.map((task) => task.parentTaskId), [parentId, parentId]);

      await repository.toggleSubtask(first, true);
      subtasks = await repository.watchSubtasks(parentId).first;
      expect(subtasks.first.isCompleted, isTrue);
      expect(subtasks.last.isCompleted, isFalse);
      // Subtasks are not top-level tasks.
      expect(await repository.watchTasks().first, hasLength(1));
      expect(await repository.watchOpenCount().first, 1);

      await repository.reorderSubtasks(parentId, [second, first]);
      subtasks = await repository.watchSubtasks(parentId).first;
      expect(subtasks.map((task) => task.id), [second, first]);
    });

    test('are deleted and restored together with the parent', () async {
      final parentId = await parent();
      final subtaskId = await repository.addSubtask(
        parentId: parentId,
        title: 'Draft outline',
      );

      await repository.deleteTask(parentId);
      expect(await repository.findById(parentId), isNull);
      expect(await repository.findById(subtaskId), isNull);
      expect(await repository.watchSubtasks(parentId).first, isEmpty);

      await repository.restoreTask(parentId);
      expect(await repository.findById(parentId), isNotNull);
      expect(await repository.findById(subtaskId), isNotNull);
      final restored = await repository.watchSubtasks(parentId).first;
      expect(restored.single.id, subtaskId);
    });

    test('cannot nest a subtask inside another subtask', () async {
      final parentId = await parent();
      final subtaskId = await repository.addSubtask(
        parentId: parentId,
        title: 'Child',
      );
      expect(
        () => repository.addSubtask(parentId: subtaskId, title: 'Grandchild'),
        throwsA(isA<Exception>()),
      );
    });
  });
}

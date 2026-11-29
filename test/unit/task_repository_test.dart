import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/core/errors/app_exception.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/task_repository.dart';

void main() {
  late AppDatabase database;
  late TaskRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = TaskRepository(database.taskDao);
  });

  tearDown(() async => database.close());

  test('creates a task and exposes it through the reactive stream', () async {
    final id = await repository.createTask(
      title: 'Finish the Android report',
      category: TaskCategory.study,
      priority: TaskPriority.high,
      notes: 'Include the requirement table',
      dueDate: DateTime(2026, 12, 1),
    );

    final tasks = await repository.watchTasks().first;

    expect(tasks, hasLength(1));
    expect(tasks.single.id, id);
    expect(tasks.single.title, 'Finish the Android report');
    expect(tasks.single.category, TaskCategory.study);
    expect(tasks.single.priority, TaskPriority.high);
    expect(tasks.single.isCompleted, isFalse);
    expect(tasks.single.dueDate, DateTime(2026, 12, 1));
  });

  test('completes and reopens a task, storing completedAt', () async {
    final id = await repository.createTask(
      title: 'Workout',
      category: TaskCategory.sport,
      priority: TaskPriority.medium,
    );

    await repository.toggleCompleted(id, true);
    var task = await repository.findById(id);
    expect(task!.isCompleted, isTrue);
    expect(task.completedAt, isNotNull);

    await repository.toggleCompleted(id, false);
    task = await repository.findById(id);
    expect(task!.isCompleted, isFalse);
    expect(task.completedAt, isNull);
  });

  test('updates and deletes a task', () async {
    final id = await repository.createTask(
      title: 'Read',
      category: TaskCategory.reading,
      priority: TaskPriority.low,
    );

    await repository.updateTask(
      id: id,
      title: 'Read 20 pages',
      category: TaskCategory.reading,
      priority: TaskPriority.medium,
    );
    expect((await repository.findById(id))!.title, 'Read 20 pages');

    await repository.deleteTask(id);
    expect(await repository.findById(id), isNull);
  });

  test('rejects a blank title before touching the database', () {
    expect(
      () => repository.createTask(
        title: '   ',
        category: TaskCategory.other,
        priority: TaskPriority.low,
      ),
      throwsA(isA<ValidationException>()),
    );
  });

  test('filters completed tasks with the completed filter', () async {
    final first = await repository.createTask(
      title: 'Done task',
      category: TaskCategory.work,
      priority: TaskPriority.low,
    );
    await repository.createTask(
      title: 'Open task',
      category: TaskCategory.work,
      priority: TaskPriority.high,
    );
    await repository.toggleCompleted(first, true);

    final completed = await repository
        .watchTasks(filter: TaskFilter.completed)
        .first;
    final open = await repository.watchTasks().first;

    expect(completed.map((task) => task.title), ['Done task']);
    expect(open, hasLength(2));
  });

  test('watchTask emits changes for a single task', () async {
    final id = await repository.createTask(
      title: 'Single',
      category: TaskCategory.personal,
      priority: TaskPriority.low,
    );

    final initial = await repository.watchTask(id).first;
    expect(initial!.isCompleted, isFalse);

    await repository.toggleCompleted(id, true);
    final updated = await repository.watchTask(id).first;
    expect(updated!.isCompleted, isTrue);
  });
}

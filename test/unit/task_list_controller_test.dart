import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/providers/di_providers.dart';
import 'package:growtrack/data/repositories/task_repository.dart';
import 'package:growtrack/features/tasks/application/task_providers.dart';
import 'package:mocktail/mocktail.dart';

class MockTaskRepository extends Mock implements TaskRepository {}

void main() {
  late MockTaskRepository repository;
  late ProviderContainer container;

  final task = Task(
    id: 7,
    title: 'Mock task',
    notes: '',
    category: TaskCategory.study,
    priority: TaskPriority.high,
    isCompleted: false,
    sortOrder: 0,
    recurrenceKind: RecurrenceKind.none,
    recurrenceInterval: 1,
    recurrenceWeekdays: 0,
    recurrenceMode: RecurrenceMode.scheduled,
    reminderMinutes: -1,
    isRecurrenceOverride: false,
    isSkipped: false,
    createdAt: DateTime(2026, 11, 1),
    updatedAt: DateTime(2026, 11, 1),
  );

  setUp(() {
    repository = MockTaskRepository();
    container = ProviderContainer(
      overrides: [taskRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
  });

  test('filter changes are held in the notifier state', () {
    final notifier = container.read(taskListControllerProvider.notifier);
    notifier.setFilter(TaskFilter.completed);
    notifier.selectCategory(TaskCategory.sport);

    final state = container.read(taskListControllerProvider);
    expect(state.filter, TaskFilter.completed);
    expect(state.category, TaskCategory.sport);
  });

  test('toggle delegates to the repository and clears the busy flag', () async {
    when(() => repository.toggleCompleted(any(), any()))
        .thenAnswer((_) async {});

    await container.read(taskListControllerProvider.notifier).toggle(task);

    verify(() => repository.toggleCompleted(7, true)).called(1);
    expect(container.read(taskListControllerProvider).busyTaskId, isNull);
  });

  test('delete removes the task through the repository', () async {
    when(() => repository.deleteTask(any())).thenAnswer((_) async {});

    await container.read(taskListControllerProvider.notifier).deleteTask(7);

    verify(() => repository.deleteTask(7)).called(1);
    expect(container.read(taskListControllerProvider).busyTaskId, isNull);
  });
}

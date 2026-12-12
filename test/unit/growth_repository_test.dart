import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/core/utils/app_date.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/growth_repository.dart';
import 'package:growtrack/data/repositories/habit_repository.dart';
import 'package:growtrack/data/repositories/journal_repository.dart';
import 'package:growtrack/data/repositories/task_repository.dart';
import 'package:growtrack/domain/growth.dart';

void main() {
  late AppDatabase database;
  late GrowthRepository growth;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    growth = GrowthRepository(database);
  });

  tearDown(() => database.close());

  test('returns an empty timeline for a new database', () async {
    final timeline = await growth.load();
    expect(timeline.isEmpty, isTrue);
    expect(timeline.totalMoments, 0);
  });

  test('builds events from real tasks, journal and habit rows', () async {
    final tasks = TaskRepository(database.taskDao);
    final taskId = await tasks.createTask(
      title: 'Finish the thesis chapter',
      category: TaskCategory.study,
      priority: TaskPriority.high,
    );
    await tasks.toggleCompleted(taskId, true);

    await JournalRepository(database.journalDao).saveEntry(
      JournalDraft(
        date: AppDate.today(),
        bestMoment: 'A quiet morning',
        gratitude: 'Good coffee',
      ),
    );

    final habits = HabitRepository(database.habitDao);
    final habitId = await habits.createHabit(
      title: 'Read 20 pages',
      scheduleKind: HabitScheduleKind.daily,
      weekdays: 127,
      kind: HabitKind.checkbox,
    );
    await habits.setValue(habitId, AppDate.today(), 1);

    final timeline = await growth.load();
    expect(timeline.totalMoments, 3);
    expect(timeline.events.map((event) => event.kind).toSet(), {
      GrowthEventKind.task,
      GrowthEventKind.journal,
      GrowthEventKind.habit,
    });
    expect(
      timeline.events.map((event) => event.title),
      containsAll([
        'Finish the thesis chapter',
        'A quiet morning',
        'Read 20 pages',
      ]),
    );
    expect(timeline.completedTasks, 1);
    expect(timeline.reflections, 1);
    expect(timeline.habitDays, 1);
    expect(timeline.activeDays, 1);
  });

  test('excludes soft-deleted records and keeps newest first', () async {
    final tasks = TaskRepository(database.taskDao);
    final kept = await tasks.createTask(
      title: 'Kept task',
      category: TaskCategory.work,
      priority: TaskPriority.medium,
    );
    final removed = await tasks.createTask(
      title: 'Removed task',
      category: TaskCategory.work,
      priority: TaskPriority.low,
    );
    await tasks.toggleCompleted(kept, true);
    await tasks.toggleCompleted(removed, true);
    await tasks.deleteTask(removed);

    final timeline = await growth.load();
    expect(timeline.events.single.title, 'Kept task');

    // Events are ordered newest first.
    final partial = await growth.load();
    final dates = partial.events.map((event) => event.date).toList();
    final sorted = [...dates]..sort((a, b) => b.compareTo(a));
    expect(dates, sorted);
  });
}

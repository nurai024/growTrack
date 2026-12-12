import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/habit_repository.dart';
import 'package:growtrack/data/repositories/journal_repository.dart';
import 'package:growtrack/data/repositories/long_term_goal_repository.dart';
import 'package:growtrack/data/repositories/search_repository.dart';
import 'package:growtrack/data/repositories/task_repository.dart';
import 'package:growtrack/domain/search.dart';

void main() {
  late AppDatabase database;
  late SearchRepository search;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    search = SearchRepository(database.searchDao);
  });

  tearDown(() => database.close());

  Future<int> seedTask(String title, {String notes = ''}) {
    return TaskRepository(database.taskDao).createTask(
      title: title,
      category: TaskCategory.work,
      priority: TaskPriority.medium,
      notes: notes,
    );
  }

  test('finds matches across tasks, journals, habits, goals and milestones', () async {
    final taskId = await seedTask('Plan sunrise walk', notes: 'at the lake');
    final parent = await seedTask('Sunrise project');
    await TaskRepository(database.taskDao).addSubtask(
      parentId: parent,
      title: 'Sunrise reading list',
    );
    final journalId = await JournalRepository(database.journalDao).saveEntry(
      JournalDraft(date: DateTime(2026, 12, 1), bestMoment: 'Sunrise at seven'),
    );
    final habitId = await HabitRepository(database.habitDao).createHabit(
      title: 'Sunrise stretch',
      scheduleKind: HabitScheduleKind.daily,
      weekdays: 127,
      kind: HabitKind.checkbox,
    );
    final goalRepository = LongTermGoalRepository(database.longTermGoalDao);
    final goalId = await goalRepository.createGoal(
      title: 'See the sunrise from a mountain',
      category: GoalCategory.personal,
    );
    final milestoneId = await goalRepository.addMilestone(
      goalId: goalId,
      title: 'Book a sunrise cabin',
    );

    final results = await search.search('sunrise');
    expect(results.total, 7);
    expect(
      results.hits.map((hit) => hit.category).toSet(),
      {
        SearchCategory.task,
        SearchCategory.subtask,
        SearchCategory.journal,
        SearchCategory.habit,
        SearchCategory.goal,
        SearchCategory.milestone,
      },
    );

    final hitByCategory = {
      for (final hit in results.hits) hit.category: hit,
    };
    // Two tasks match, so both must appear; their tie order is not guaranteed.
    expect(
      results.hits
          .where((hit) => hit.category == SearchCategory.task)
          .map((hit) => hit.id),
      containsAll([taskId, parent]),
    );
    expect(hitByCategory[SearchCategory.subtask]!.parentId, parent);
    expect(
      hitByCategory[SearchCategory.subtask]!.context,
      'Sunrise project',
    );
    expect(hitByCategory[SearchCategory.journal]!.id, journalId);
    expect(hitByCategory[SearchCategory.journal]!.date, DateTime(2026, 12, 1));
    expect(hitByCategory[SearchCategory.habit]!.id, habitId);
    expect(hitByCategory[SearchCategory.goal]!.id, goalId);
    expect(hitByCategory[SearchCategory.milestone]!.parentId, goalId);
    expect(hitByCategory[SearchCategory.milestone]!.id, milestoneId);

    // Grouping preserves the presentation order.
    expect(
      results.grouped.keys.toList(),
      [
        SearchCategory.task,
        SearchCategory.subtask,
        SearchCategory.journal,
        SearchCategory.habit,
        SearchCategory.goal,
        SearchCategory.milestone,
      ],
    );
  });

  test('searches journal fields beyond the headline', () async {
    await JournalRepository(database.journalDao).saveEntry(
      JournalDraft(
        date: DateTime(2026, 12, 2),
        bestMoment: 'Quiet morning',
        gratitude: 'A patient friend',
      ),
    );

    final results = await search.search('patient');
    expect(results.hits.single.category, SearchCategory.journal);
  });

  test('excludes deleted tasks, habits, journals and goals', () async {
    final taskId = await seedTask('Snapshot task');
    final habitId = await HabitRepository(database.habitDao).createHabit(
      title: 'Snapshot habit',
      scheduleKind: HabitScheduleKind.daily,
      weekdays: 127,
      kind: HabitKind.checkbox,
    );
    final journalId = await JournalRepository(database.journalDao).saveEntry(
      JournalDraft(date: DateTime(2026, 12, 3), bestMoment: 'Snapshot journal'),
    );
    final goalRepository = LongTermGoalRepository(database.longTermGoalDao);
    final goalId = await goalRepository.createGoal(
      title: 'Snapshot goal',
      category: GoalCategory.personal,
    );

    await TaskRepository(database.taskDao).deleteTask(taskId);
    await HabitRepository(database.habitDao).deleteHabit(habitId);
    await JournalRepository(database.journalDao).deleteEntry(journalId);
    await goalRepository.deleteGoal(goalId);

    expect((await search.search('snapshot')).total, 0);
  });

  test('treats SQL wildcard characters literally', () async {
    await seedTask('50% done');
    await seedTask('50 done');

    final results = await search.search('50%');
    expect(results.total, 1);
    expect(results.hits.single.title, '50% done');
  });

  test('empty and whitespace queries return nothing', () async {
    await seedTask('Anything');
    expect((await search.search('')).total, 0);
    expect((await search.search('   ')).total, 0);
  });
}

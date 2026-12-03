import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/core/errors/app_exception.dart';
import 'package:growtrack/core/utils/app_date.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/long_term_goal_repository.dart';

void main() {
  late AppDatabase database;
  late LongTermGoalRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = LongTermGoalRepository(database.longTermGoalDao);
  });

  tearDown(() async => database.close());

  Future<int> createGoal({
    GoalProgressSource progressSource = GoalProgressSource.manual,
    double target = 10,
    double manual = 0,
    int? habitId,
  }) {
    return repository.createGoal(
      title: 'Portfolio',
      category: GoalCategory.career,
      targetValue: target,
      progressSource: progressSource,
      linkedHabitId: habitId,
      manualProgress: manual,
    );
  }

  test('create validates tracked sources and requires a target', () async {
    expect(
      () => repository.createGoal(
        title: '',
        category: GoalCategory.study,
        targetValue: 10,
      ),
      throwsA(isA<ValidationException>()),
    );
    expect(
      () => repository.createGoal(
        title: 'Tracked',
        category: GoalCategory.study,
        targetValue: 0,
        progressSource: GoalProgressSource.completedTasks,
      ),
      throwsA(isA<ValidationException>()),
    );
    expect(
      () => repository.createGoal(
        title: 'Habit goal',
        category: GoalCategory.study,
        targetValue: 10,
        progressSource: GoalProgressSource.habit,
      ),
      throwsA(isA<ValidationException>()),
    );
  });

  test(
    'manual progress is clamped to the target and cannot go negative',
    () async {
      final id = await createGoal();
      await repository.setManualProgress(id, 5);
      var goal = await repository.findById(id);
      expect(goal!.manualProgress, 5);

      expect(
        () => repository.setManualProgress(id, 11),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => repository.setManualProgress(id, -1),
        throwsA(isA<ValidationException>()),
      );
    },
  );

  test(
    'tracked sources reject manual edits so progress is never doubled',
    () async {
      final id = await createGoal(
        progressSource: GoalProgressSource.completedTasks,
      );
      expect(
        () => repository.setManualProgress(id, 3),
        throwsA(isA<ValidationException>()),
      );
    },
  );

  test('completed tasks count once and only after the goal existed', () async {
    final id = await createGoal(
      progressSource: GoalProgressSource.completedTasks,
      target: 3,
    );
    final goal = await repository.findById(id);
    final yesterday = goal!.createdAt.subtract(const Duration(days: 1));

    // Existing completion before the goal was created must not count.
    await database
        .into(database.tasks)
        .insert(
          TasksCompanion.insert(
            title: 'Old task',
            category: TaskCategory.study,
            priority: TaskPriority.medium,
            createdAt: yesterday,
            updatedAt: yesterday,
            isCompleted: const Value(true),
            completedAt: Value(yesterday),
          ),
        );
    await database
        .into(database.tasks)
        .insert(
          TasksCompanion.insert(
            title: 'New task',
            category: TaskCategory.study,
            priority: TaskPriority.medium,
            createdAt: goal.createdAt,
            updatedAt: goal.createdAt,
            isCompleted: const Value(true),
            completedAt: Value(goal.createdAt.add(const Duration(minutes: 1))),
          ),
        );
    // A subtask must not double count the parent's completion.
    await database
        .into(database.tasks)
        .insert(
          TasksCompanion.insert(
            title: 'Subtask',
            category: TaskCategory.study,
            priority: TaskPriority.medium,
            parentTaskId: const Value(1),
            createdAt: goal.createdAt,
            updatedAt: goal.createdAt,
            isCompleted: const Value(true),
            completedAt: Value(goal.createdAt.add(const Duration(minutes: 2))),
          ),
        );

    final summary = (await repository.watchSummaries().first).single;
    expect(summary.progress.current, 1);
    expect(summary.progress.ratio, closeTo(1 / 3, 0.001));
  });

  test(
    'habit check-ins count only completed entries after the goal date',
    () async {
      final habitId = await database
          .into(database.habits)
          .insert(
            HabitsCompanion.insert(
              title: 'Read',
              targetValue: const Value(3),
              startDate: AppDate.addDays(AppDate.today(), -10),
              createdAt: AppDate.addDays(AppDate.today(), -10),
              updatedAt: AppDate.addDays(AppDate.today(), -10),
            ),
          );
      await createGoal(
        progressSource: GoalProgressSource.habit,
        target: 2,
        habitId: habitId,
      );
      await database.habitDao.setEntry(
        habitId: habitId,
        day: AppDate.today(),
        value: 4,
      );
      await database.habitDao.setEntry(
        habitId: habitId,
        day: AppDate.addDays(AppDate.today(), -1),
        value: 10,
      );

      final summary = (await repository.watchSummaries().first).single;
      // Only today's completed entry counts for a goal created today.
      expect(summary.progress.current, 1);
    },
  );

  test('focus minutes come from completed focus sessions only', () async {
    final id = await createGoal(
      progressSource: GoalProgressSource.focusMinutes,
      target: 60,
    );
    final goal = await repository.findById(id);
    final start = goal!.createdAt.add(const Duration(minutes: 1));
    await database
        .into(database.focusSessions)
        .insert(
          FocusSessionsCompanion.insert(
            phase: FocusPhase.focus,
            status: FocusStatus.completed,
            plannedSeconds: 45 * 60,
            elapsedSeconds: const Value(45 * 60),
            startedAt: start,
            createdAt: start,
            updatedAt: start,
          ),
        );
    await database
        .into(database.focusSessions)
        .insert(
          FocusSessionsCompanion.insert(
            phase: FocusPhase.shortBreak,
            status: FocusStatus.completed,
            plannedSeconds: 5 * 60,
            elapsedSeconds: const Value(5 * 60),
            startedAt: start,
            createdAt: start,
            updatedAt: start,
          ),
        );

    final summary = (await repository.watchSummaries().first).single;
    expect(summary.progress.current, 45);
  });

  test('milestones drive progress when no target is set', () async {
    final id = await repository.createGoal(
      title: 'Read more',
      category: GoalCategory.personal,
    );
    await repository.addMilestone(goalId: id, title: 'One book');
    final second = await repository.addMilestone(
      goalId: id,
      title: 'Two books',
    );
    await repository.toggleMilestone(second, true);

    final summary = (await repository.watchSummaries().first).single;
    expect(summary.progress.totalMilestones, 2);
    expect(summary.progress.completedMilestones, 1);
    expect(summary.progress.ratio, 0.5);
    expect(summary.progress.progressLabel(''), '1 of 2 milestones');
  });

  test('completion history, archive and delete keep history honest', () async {
    final id = await createGoal();
    await repository.setCompleted(id, true);
    var goal = await repository.findById(id);
    expect(goal!.completedAt, isNotNull);

    await repository.setArchived(id, true);
    goal = await repository.findById(id);
    expect(goal!.archivedAt, isNotNull);
    expect(goal.completedAt, isNotNull);

    await repository.setArchived(id, false);
    await repository.setCompleted(id, false);
    goal = await repository.findById(id);
    expect(goal!.completedAt, isNull);

    await repository.deleteGoal(id);
    expect(await repository.findById(id), isNull);
    expect(await repository.watchMilestones(id).first, isEmpty);
  });
}

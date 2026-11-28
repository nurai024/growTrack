import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/goal_repository.dart';

void main() {
  late AppDatabase database;
  late GoalRepository repository;
  final day = DateTime(2026, 11, 20);

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = GoalRepository(database.goalDao);
  });

  tearDown(() async => database.close());

  Future<GoalWithProgress> createGoal() async {
    await repository.setTarget(day: day, type: GoalType.study, targetHours: 4);
    final goals = await repository.watchDay(day).first;
    return goals.single;
  }

  test(
    'separate sessions accumulate instead of overwriting each other',
    () async {
      final goal = await createGoal();

      await repository.logProgress(
        goal: goal,
        hours: 0.5,
        sessionKey: 'session-1',
      );
      await repository.logProgress(
        goal: goal,
        hours: 0.25,
        sessionKey: 'session-2',
      );

      final updated = await repository.watchDay(day).first;
      expect(updated.single.achievedHours, closeTo(0.75, 0.001));
      expect(await database.goalDao.sessionCount(goal.goal.id), 2);
    },
  );

  test('replaying the same session key cannot double count', () async {
    final goal = await createGoal();
    const key = 'same-action';

    await repository.logProgress(goal: goal, hours: 1, sessionKey: key);
    await repository.logProgress(goal: goal, hours: 1, sessionKey: key);
    await repository.logProgress(goal: goal, hours: 1, sessionKey: key);

    final updated = await repository.watchDay(day).first;
    expect(updated.single.achievedHours, closeTo(1, 0.001));
    expect(await database.goalDao.sessionCount(goal.goal.id), 1);
  });

  test('total progress is clamped to a 24 hour day', () async {
    final goal = await createGoal();

    await repository.logProgress(goal: goal, hours: 12, sessionKey: 'a');
    await repository.logProgress(goal: goal, hours: 12, sessionKey: 'b');
    await repository.logProgress(goal: goal, hours: 5, sessionKey: 'c');

    final updated = await repository.watchDay(day).first;
    expect(updated.single.achievedHours, closeTo(24, 0.001));
  });
}

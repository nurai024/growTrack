import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/core/utils/app_date.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/focus_repository.dart';
import 'package:growtrack/data/repositories/goal_repository.dart';
import 'package:growtrack/data/repositories/habit_repository.dart';
import 'package:growtrack/data/repositories/journal_repository.dart';

/// These queries feed the weekly review and the achievements screen, so they
/// are tested against a real in-memory database rather than mocked rows.
void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async => database.close());

  test('habit check-ins only count days that reached the target', () async {
    final habits = HabitRepository(database.habitDao);
    final id = await habits.createHabit(
      title: 'Read',
      kind: HabitKind.measurable,
      targetValue: 10,
      unit: 'pages',
      scheduleKind: HabitScheduleKind.daily,
      weekdays: 127,
    );
    final today = AppDate.today();
    await habits.setValue(id, today, 10);
    await habits.setValue(id, AppDate.addDays(today, -1), 4);
    await habits.setValue(id, AppDate.addDays(today, -2), 12);

    expect(await habits.totalCompletedEntries(), 2);
  });

  test('focus minutes exclude breaks and cancelled sessions', () async {
    final focus = FocusRepository(database.focusDao);
    final day = DateTime(2026, 11, 24, 9);
    final now = DateTime(2026, 11, 24, 10);

    Future<void> insert({
      required FocusPhase phase,
      required FocusStatus status,
      required int elapsed,
      required DateTime startedAt,
    }) => database.focusDao.insertSession(
      FocusSessionsCompanion.insert(
        phase: phase,
        status: status,
        plannedSeconds: elapsed,
        elapsedSeconds: Value(elapsed),
        startedAt: startedAt,
        createdAt: now,
        updatedAt: now,
        endedAt: Value(startedAt),
      ),
    );

    await insert(
      phase: FocusPhase.focus,
      status: FocusStatus.completed,
      elapsed: 1500,
      startedAt: day,
    );
    await insert(
      phase: FocusPhase.focus,
      status: FocusStatus.completed,
      elapsed: 900,
      startedAt: day.add(const Duration(hours: 2)),
    );
    await insert(
      phase: FocusPhase.shortBreak,
      status: FocusStatus.completed,
      elapsed: 300,
      startedAt: day.add(const Duration(hours: 3)),
    );
    await insert(
      phase: FocusPhase.focus,
      status: FocusStatus.cancelled,
      elapsed: 1200,
      startedAt: day.add(const Duration(hours: 4)),
    );

    expect(
      await focus.completedMinutesBetween(day, AppDate.addDays(day, 1)),
      40,
    );
    expect(await focus.completedSessionCount(), 2);
  });

  test('goal hours are aggregated per type without double counting', () async {
    final goals = GoalRepository(database.goalDao);
    final day = DateTime(2026, 11, 24);
    await goals.setTarget(day: day, type: GoalType.study, targetHours: 3);
    final goal = (await goals.watchDay(day).first).single;

    await goals.logProgress(goal: goal, hours: 1.5, sessionKey: 'a');
    await goals.logProgress(goal: goal, hours: 0.5, sessionKey: 'b');
    // Replaying a session key must not add the same work twice.
    await goals.logProgress(goal: goal, hours: 0.5, sessionKey: 'b');

    await goals.setTarget(day: day, type: GoalType.reading, targetHours: 1);
    final reading = (await goals.watchDay(day).first).firstWhere(
      (entry) => entry.goal.type == GoalType.reading,
    );
    await goals.logProgress(goal: reading, hours: 0.75, sessionKey: 'c');

    final totals = await goals.achievedHoursByType();
    expect(totals[GoalType.study], closeTo(2.0, 0.001));
    expect(totals[GoalType.reading], closeTo(0.75, 0.001));
  });

  test('journal count and dates come from stored entries only', () async {
    final journals = JournalRepository(database.journalDao);
    await journals.saveEntry(
      JournalDraft(date: DateTime(2026, 11, 23), bestMoment: 'One'),
    );
    await journals.saveEntry(
      JournalDraft(date: DateTime(2026, 11, 24), bestMoment: 'Two'),
    );

    expect(await journals.count(), 2);
    final all = await journals.all();
    expect(all.map((entry) => entry.date).toSet(), {
      DateTime(2026, 11, 23),
      DateTime(2026, 11, 24),
    });
  });
}

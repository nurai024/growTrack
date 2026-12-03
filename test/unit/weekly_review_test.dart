import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/domain/weekly_review.dart';

void main() {
  // Thursday, so the week is still in progress when the review is opened.
  final today = DateTime(2026, 11, 26);
  final monday = DateTime(2026, 11, 23);

  WeeklyReviewSnapshot compute({DateTime? weekStart}) =>
      WeeklyReviewCalculator.compute(
        today: today,
        weekStart: weekStart,
        taskCompletions: [
          DateTime(2026, 11, 25, 9), // this week
          DateTime(2026, 11, 23, 18), // this week
          DateTime(2026, 11, 20, 10), // previous week
          DateTime(2026, 11, 1, 10), // older
        ],
        productivityDays: [
          WeeklyProductivityDay(
            date: DateTime(2026, 11, 23),
            usefulHours: 6,
            unproductiveHours: 2,
          ),
          WeeklyProductivityDay(
            date: DateTime(2026, 11, 24),
            usefulHours: 3,
            unproductiveHours: 1,
          ),
          WeeklyProductivityDay(
            date: DateTime(2026, 11, 20),
            usefulHours: 2,
            unproductiveHours: 2,
          ),
        ],
        focusSessions: [
          WeeklyFocusSession(
            startedAt: DateTime(2026, 11, 23, 9),
            seconds: 1500,
          ),
          WeeklyFocusSession(
            startedAt: DateTime(2026, 11, 25, 9),
            seconds: 900,
          ),
          WeeklyFocusSession(
            startedAt: DateTime(2026, 11, 20, 9),
            seconds: 600,
          ),
        ],
        habits: [
          WeeklyHabitInput(
            title: 'Read',
            weekdays: 127,
            restWeekdays: 0,
            startDate: DateTime(2026, 11, 1),
            completedDays: {
              DateTime(2026, 11, 23),
              DateTime(2026, 11, 25),
            },
            restDays: {DateTime(2026, 11, 24)},
          ),
        ],
        goals: [
          WeeklyGoalInput(
            title: 'Learn Flutter',
            progressPercent: 50,
            milestoneCompletedAt: [DateTime(2026, 11, 23, 12)],
          ),
          WeeklyGoalInput(
            title: 'Finish course',
            progressPercent: 100,
            completedAt: DateTime(2026, 11, 24, 12),
            milestoneCompletedAt: [DateTime(2026, 11, 10)],
          ),
          WeeklyGoalInput(
            title: 'Archived goal',
            progressPercent: 10,
            archivedAt: DateTime(2026, 11, 1),
          ),
        ],
        journalDates: [
          DateTime(2026, 11, 23),
          DateTime(2026, 11, 23), // duplicate day
          DateTime(2026, 11, 24),
          DateTime(2026, 11, 20),
        ],
      );

  test('uses a Monday to Sunday week and counts the right tasks', () {
    final result = compute();
    expect(result.weekStart, monday);
    expect(result.weekEnd, DateTime(2026, 11, 29));
    expect(result.taskCompletions, 2);
    expect(result.previousTaskCompletions, 1);
  });

  test('averages productivity over tracked days only', () {
    final result = compute();
    expect(result.trackedDays, 2);
    expect(result.productivityAverage, closeTo(75, 0.001));
    expect(result.usefulHours, closeTo(9, 0.001));
    expect(result.previousProductivityAverage, closeTo(50, 0.001));
    expect(result.productivityGrowth, closeTo(50, 0.001));
  });

  test('reports no growth baseline when the previous week is empty', () {
    final result = WeeklyReviewCalculator.compute(
      today: today,
      taskCompletions: const [],
      productivityDays: [
        WeeklyProductivityDay(
          date: DateTime(2026, 11, 25),
          usefulHours: 4,
          unproductiveHours: 0,
        ),
      ],
      focusSessions: const [],
      habits: const [],
      goals: const [],
      journalDates: const [],
    );
    expect(result.productivityAverage, 100);
    expect(result.productivityGrowth, isNull);
  });

  test('habit rate excludes rest days, off-schedule days and the future', () {
    final result = compute();
    final habit = result.habits.single;
    // Mon/Wed/Thu were scheduled and elapsed; Tue was a rest day and Fri-Sun
    // have not happened yet.
    expect(habit.scheduledDays, 3);
    expect(habit.completedDays, 2);
    expect(result.habitCompletionRate, closeTo(2 / 3, 0.001));
    expect(result.habitScheduledSlots, 3);
    expect(result.habitCompletedSlots, 2);
  });

  test('habit start date after the week start is respected', () {
    final result = WeeklyReviewCalculator.compute(
      today: today,
      taskCompletions: const [],
      productivityDays: const [],
      focusSessions: const [],
      habits: [
        WeeklyHabitInput(
          title: 'New habit',
          weekdays: 127,
          restWeekdays: 0,
          startDate: DateTime(2026, 11, 25),
          completedDays: {DateTime(2026, 11, 25)},
          restDays: const {},
        ),
      ],
      goals: const [],
      journalDates: const [],
    );
    expect(result.habits.single.scheduledDays, 2); // Wed + Thu only
    expect(result.habits.single.completedDays, 1);
  });

  test('counts active goals, completions and milestones separately', () {
    final result = compute();
    expect(result.activeGoals, 1);
    expect(result.goalsCompletedThisWeek, 1);
    expect(result.milestonesCompletedThisWeek, 1);
    expect(result.averageGoalProgress, closeTo(50, 0.001));
  });

  test('counts distinct journal days inside the week', () {
    expect(compute().journalDays, 2);
  });

  test('counts focus minutes from this week and the previous week', () {
    final result = compute();
    expect(result.focusMinutes, 40);
    expect(result.focusSessions, 2);
    expect(result.previousFocusMinutes, 10);
  });

  test('reports no data when everything is empty', () {
    final result = WeeklyReviewCalculator.compute(
      today: today,
      taskCompletions: const [],
      productivityDays: const [],
      focusSessions: const [],
      habits: const [],
      goals: const [],
      journalDates: const [],
    );
    expect(result.hasAnyData, isFalse);
    expect(result.habitCompletionRate, 0);
    expect(result.averageGoalProgress, 0);
  });
}

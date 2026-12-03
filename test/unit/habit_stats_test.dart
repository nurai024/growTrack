import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/domain/habit_stats.dart';

DateTime day(int dayNumber) => DateTime(2026, 11, dayNumber);

Set<DateTime> days(Iterable<int> values) => {
  for (final value in values) day(value),
};

void main() {
  HabitStats compute({
    required Set<DateTime> completed,
    Set<DateTime> rest = const {},
    Set<DateTime> partial = const {},
    int weekdays = 127,
    int restWeekdays = 0,
    DateTime? today,
    DateTime? start,
  }) {
    return HabitStatsCalculator.compute(
      completedDays: completed,
      partialDays: partial,
      restDays: rest,
      weekdays: weekdays,
      restWeekdays: restWeekdays,
      today: today ?? day(29),
      startDate: start ?? day(1),
    );
  }

  test('daily streak counts consecutive completed days', () {
    final stats = compute(completed: days([25, 26, 27, 28, 29]));
    expect(stats.currentStreak, 5);
    expect(stats.longestStreak, 5);
    expect(stats.completedDays, 5);
  });

  test('an unfinished today does not break yesterday\'s streak', () {
    final stats = compute(completed: days([25, 26, 27, 28]));
    expect(stats.currentStreak, 4);
  });

  test('a missed past day breaks the live streak', () {
    final stats = compute(completed: days([24, 25, 27, 28]));
    expect(stats.currentStreak, 2);
    expect(stats.longestStreak, 2);
  });

  test('rest recovery forgives a missed day without counting it done', () {
    final forgiven = compute(
      completed: days([24, 25, 27, 28]),
      rest: days([26]),
    );
    expect(forgiven.currentStreak, 4);
    expect(forgiven.completedDays, 4);
    expect(forgiven.restDays, 1);
    // The missed day is not silently included in the completion count.
    expect(forgiven.completedDays, isNot(5));
  });

  test('rest weekdays never break a streak', () {
    // Sunday (weekday 7) is a planned rest day; Saturday 28 is completed.
    final stats = compute(completed: days([23, 24, 25, 26, 27, 28]));
    final withSundayRest = compute(
      completed: days([23, 24, 25, 26, 27, 28]),
      restWeekdays: 64,
    );
    expect(stats.requiredDays, 29);
    expect(withSundayRest.requiredDays, 24);
    expect(withSundayRest.currentStreak, 6);
  });

  test('non-scheduled weekdays are ignored by streaks and rates', () {
    // Wednesday-only custom schedule: 4, 11, 18, 25 Nov 2026.
    const wednesdayOnly = 4; // 1 << 2
    final stats = compute(
      completed: days([4, 11, 18, 25]),
      weekdays: wednesdayOnly,
    );
    expect(stats.currentStreak, 4);
    expect(stats.requiredDays, 4);
    expect(stats.weeklyRate, 1);
  });

  test('weekly and monthly rates exclude rest and unscheduled days', () {
    final stats = compute(
      completed: days([26, 27, 28]),
      today: day(28),
      start: day(1),
    );
    // Week of 22-28 has seven required days, three completed.
    expect(stats.weeklyRate, closeTo(3 / 7, 0.001));
    // November has 28 required days, three completed.
    expect(stats.monthlyRate, closeTo(3 / 28, 0.001));
  });

  test('longest streak keeps an earlier run in the window', () {
    final stats = compute(
      completed: days([2, 3, 4, 5, 6, 20, 21]),
      today: day(21),
      start: day(1),
    );
    expect(stats.longestStreak, 5);
    expect(stats.currentStreak, 2);
  });

  test('status distinguishes rest, missed, partial and upcoming days', () {
    final completed = days([28]);
    final rest = days([27]);
    final partial = days([26]);

    expect(
      HabitStatsCalculator.statusFor(
        day: day(29),
        today: day(29),
        weekdays: 127,
        restWeekdays: 0,
        completedDays: completed,
        restDays: rest,
        partialDays: partial,
      ),
      HabitDayStatus.upcoming,
    );
    expect(
      HabitStatsCalculator.statusFor(
        day: day(28),
        today: day(29),
        weekdays: 127,
        restWeekdays: 0,
        completedDays: completed,
        restDays: rest,
        partialDays: partial,
      ),
      HabitDayStatus.done,
    );
    expect(
      HabitStatsCalculator.statusFor(
        day: day(27),
        today: day(29),
        weekdays: 127,
        restWeekdays: 0,
        completedDays: completed,
        restDays: rest,
        partialDays: partial,
      ),
      HabitDayStatus.rest,
    );
    expect(
      HabitStatsCalculator.statusFor(
        day: day(26),
        today: day(29),
        weekdays: 127,
        restWeekdays: 0,
        completedDays: completed,
        restDays: rest,
        partialDays: partial,
      ),
      HabitDayStatus.missed,
    );
    expect(
      HabitStatsCalculator.statusFor(
        day: day(25),
        today: day(29),
        weekdays: 127,
        restWeekdays: 0,
        completedDays: completed,
        restDays: rest,
        partialDays: partial,
      ),
      HabitDayStatus.missed,
    );
  });

  test('heatmap returns trailing days without future dates', () {
    final heat = HabitStatsCalculator.heatmapDays(day(29), weeks: 2);
    expect(heat, hasLength(14));
    expect(heat.last, day(29));
    expect(heat.first, day(16));
  });
}

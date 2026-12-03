import '../../core/utils/app_date.dart';
import 'productivity_calculator.dart';

/// One tracked day inside a weekly review. Hours are stored exactly as the user
/// entered them; the percentage is derived on read.
class WeeklyProductivityDay {
  const WeeklyProductivityDay({
    required this.date,
    required this.usefulHours,
    required this.unproductiveHours,
  });

  final DateTime date;
  final double usefulHours;
  final double unproductiveHours;

  double get percentage => ProductivityCalculator.percentage(
    usefulHours: usefulHours,
    unproductiveHours: unproductiveHours,
  );
}

/// A completed focus session. Only completed focus phases reach this type, so
/// breaks never inflate the weekly total.
class WeeklyFocusSession {
  const WeeklyFocusSession({required this.startedAt, required this.seconds});

  final DateTime startedAt;
  final int seconds;
}

/// A habit with the days it was completed and the days it was rested.
///
/// Rest days are excluded from the denominator instead of being counted as
/// missed, which keeps the weekly completion rate honest.
class WeeklyHabitInput {
  const WeeklyHabitInput({
    required this.title,
    required this.weekdays,
    required this.restWeekdays,
    required this.startDate,
    required this.completedDays,
    required this.restDays,
  });

  final String title;

  /// Bitmask, Monday = bit 0.
  final int weekdays;

  /// Bitmask of planned rest weekdays, Monday = bit 0.
  final int restWeekdays;
  final DateTime startDate;
  final Set<DateTime> completedDays;
  final Set<DateTime> restDays;
}

class WeeklyGoalInput {
  const WeeklyGoalInput({
    required this.title,
    required this.progressPercent,
    this.completedAt,
    this.archivedAt,
    this.milestoneCompletedAt = const [],
  });

  final String title;

  /// 0..100, derived by the goal repository from a single progress source.
  final double progressPercent;
  final DateTime? completedAt;
  final DateTime? archivedAt;
  final List<DateTime> milestoneCompletedAt;

  bool get isActive => completedAt == null && archivedAt == null;
}

/// Per-habit weekly numbers shown as a row in the review.
class HabitWeekStat {
  const HabitWeekStat({
    required this.title,
    required this.scheduledDays,
    required this.completedDays,
  });

  final String title;
  final int scheduledDays;
  final int completedDays;

  double get rate => scheduledDays == 0 ? 0 : completedDays / scheduledDays;
}

/// Everything the Weekly Review screen shows, computed from stored rows.
class WeeklyReviewSnapshot {
  const WeeklyReviewSnapshot({
    required this.weekStart,
    required this.today,
    required this.taskCompletions,
    required this.previousTaskCompletions,
    required this.trackedDays,
    required this.productivityAverage,
    required this.usefulHours,
    required this.previousProductivityAverage,
    required this.focusMinutes,
    required this.previousFocusMinutes,
    required this.focusSessions,
    required this.habits,
    required this.journalDays,
    required this.activeGoals,
    required this.goalsCompletedThisWeek,
    required this.milestonesCompletedThisWeek,
    required this.averageGoalProgress,
  });

  final DateTime weekStart;
  final DateTime today;
  final int taskCompletions;
  final int previousTaskCompletions;

  /// Days with a productivity record. Missing days are never treated as 0%.
  final int trackedDays;
  final double productivityAverage;
  final double usefulHours;

  /// Average of the week before, used for the growth comparison. Zero means
  /// there is no baseline, so growth is reported as unknown instead of +100%.
  final double previousProductivityAverage;
  final int focusMinutes;
  final int previousFocusMinutes;
  final int focusSessions;
  final List<HabitWeekStat> habits;
  final int journalDays;
  final int activeGoals;
  final int goalsCompletedThisWeek;
  final int milestonesCompletedThisWeek;

  /// Mean progress of active goals, 0..100.
  final double averageGoalProgress;

  DateTime get weekEnd => AppDate.addDays(weekStart, 6);

  int get habitScheduledSlots =>
      habits.fold<int>(0, (total, habit) => total + habit.scheduledDays);

  int get habitCompletedSlots =>
      habits.fold<int>(0, (total, habit) => total + habit.completedDays);

  /// Completed scheduled habit days divided by scheduled days. Rest days and
  /// unscheduled weekdays are excluded from both sides.
  double get habitCompletionRate => habitScheduledSlots == 0
      ? 0
      : habitCompletedSlots / habitScheduledSlots;

  double? get productivityGrowth => ProductivityCalculator.growth(
    current: productivityAverage,
    previous: previousProductivityAverage,
  );

  bool get hasAnyData =>
      taskCompletions > 0 ||
      previousTaskCompletions > 0 ||
      trackedDays > 0 ||
      focusSessions > 0 ||
      habits.isNotEmpty ||
      activeGoals > 0 ||
      goalsCompletedThisWeek > 0 ||
      journalDays > 0;
}

/// Pure aggregation for the Weekly Review.
///
/// Every ratio in the snapshot can be reproduced by hand from the inputs: the
/// productivity average only includes tracked days, habit completion only
/// counts scheduled days that were not rest days, and goal progress uses the
/// same single-source percentage the goal screen shows.
abstract final class WeeklyReviewCalculator {
  static WeeklyReviewSnapshot compute({
    required DateTime today,
    required List<DateTime> taskCompletions,
    required List<WeeklyProductivityDay> productivityDays,
    required List<WeeklyFocusSession> focusSessions,
    required List<WeeklyHabitInput> habits,
    required List<WeeklyGoalInput> goals,
    required List<DateTime> journalDates,
    DateTime? weekStart,
  }) {
    final current = AppDate.dateOnly(today);
    final start = AppDate.startOfWeek(weekStart ?? current);
    final endExclusive = AppDate.addDays(start, 7);
    final previousStart = AppDate.addDays(start, -7);

    bool inWeek(DateTime value) {
      final day = AppDate.dateOnly(value);
      return !day.isBefore(start) && day.isBefore(endExclusive);
    }

    bool inPreviousWeek(DateTime value) {
      final day = AppDate.dateOnly(value);
      return !day.isBefore(previousStart) && day.isBefore(start);
    }

    final thisWeekProductivity = productivityDays.where(
      (day) => inWeek(day.date) && day.usefulHours + day.unproductiveHours > 0,
    );
    final previousProductivity = productivityDays.where(
      (day) =>
          inPreviousWeek(day.date) &&
          day.usefulHours + day.unproductiveHours > 0,
    );

    final weekSessions = focusSessions.where(
      (session) => inWeek(session.startedAt),
    );
    final previousSessions = focusSessions.where(
      (session) => inPreviousWeek(session.startedAt),
    );

    final habitStats = <HabitWeekStat>[];
    for (final habit in habits) {
      habitStats.add(_habitStat(habit, start, endExclusive, current));
    }

    final activeGoals = goals.where((goal) => goal.isActive).toList();
    final averageGoalProgress = activeGoals.isEmpty
        ? 0.0
        : activeGoals.fold<double>(
                0,
                (total, goal) => total + goal.progressPercent.clamp(0, 100),
              ) /
              activeGoals.length;

    final journalDays = journalDates
        .where(inWeek)
        .map(AppDate.dateOnly)
        .toSet()
        .length;

    return WeeklyReviewSnapshot(
      weekStart: start,
      today: current,
      taskCompletions: taskCompletions.where(inWeek).length,
      previousTaskCompletions: taskCompletions
          .where(inPreviousWeek)
          .length,
      trackedDays: thisWeekProductivity.length,
      productivityAverage: ProductivityCalculator.average(
        thisWeekProductivity.map((day) => day.percentage),
      ),
      usefulHours: thisWeekProductivity.fold<double>(
        0,
        (total, day) => total + day.usefulHours,
      ),
      previousProductivityAverage: ProductivityCalculator.average(
        previousProductivity.map((day) => day.percentage),
      ),
      focusMinutes: weekSessions.fold<int>(
            0,
            (total, session) => total + session.seconds,
          ) ~/
          60,
      previousFocusMinutes:
          previousSessions.fold<int>(
            0,
            (total, session) => total + session.seconds,
          ) ~/
          60,
      focusSessions: weekSessions.length,
      habits: habitStats,
      journalDays: journalDays,
      activeGoals: activeGoals.length,
      goalsCompletedThisWeek: goals
          .where(
            (goal) =>
                goal.completedAt != null && inWeek(goal.completedAt!),
          )
          .length,
      milestonesCompletedThisWeek: goals.fold<int>(
        0,
        (total, goal) =>
            total +
            goal.milestoneCompletedAt.where(inWeek).length,
      ),
      averageGoalProgress: averageGoalProgress,
    );
  }

  /// Counts only the part of the week that has actually happened: future days
  /// are not "missed" habit days.
  static HabitWeekStat _habitStat(
    WeeklyHabitInput habit,
    DateTime start,
    DateTime endExclusive,
    DateTime today,
  ) {
    final lastDay = AppDate.addDays(today, 0).isBefore(endExclusive)
        ? AppDate.addDays(today, 0)
        : AppDate.addDays(endExclusive, -1);
    var scheduled = 0;
    var completed = 0;

    for (
      var day = start;
      day.isBefore(endExclusive) && !day.isAfter(lastDay);
      day = AppDate.addDays(day, 1)
    ) {
      if (day.isBefore(AppDate.dateOnly(habit.startDate))) continue;
      if (habit.restDays.contains(day)) continue;
      final bit = 1 << (day.weekday - 1);
      if (habit.restWeekdays & bit != 0) continue;
      if (habit.weekdays & bit == 0) continue;
      scheduled++;
      if (habit.completedDays.contains(day)) completed++;
    }

    return HabitWeekStat(
      title: habit.title,
      scheduledDays: scheduled,
      completedDays: completed,
    );
  }
}

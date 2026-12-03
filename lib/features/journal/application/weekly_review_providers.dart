import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/app_date.dart';
import '../../../data/providers/di_providers.dart';
import '../../../domain/weekly_review.dart';
import '../../goals/application/long_term_goal_providers.dart';
import '../../habits/application/habit_providers.dart';
import '../../productivity/application/productivity_providers.dart';
import '../../tasks/application/task_providers.dart';
import 'journal_providers.dart';

/// Real weekly statistics for the Weekly Review and the insights engine.
///
/// Every input is a row the user created. The heavy lifting lives in
/// [WeeklyReviewCalculator] so the same maths can be unit tested without a
/// database or a widget.
final weeklyReviewProvider = FutureProvider<WeeklyReviewSnapshot>((ref) async {
  final today = AppDate.today();
  final weekStart = AppDate.startOfWeek(today);
  final from = AppDate.addDays(weekStart, -7);
  final to = AppDate.addDays(weekStart, 8);

  final productivity = await ref.watch(productivityDaysProvider.future);
  final tasks = await ref.watch(taskListProvider(const TaskQuery()).future);
  final habits = await ref.watch(habitLibraryProvider.future);
  final goals = await ref.watch(goalSummariesProvider.future);
  final journal = await ref.watch(journalEntriesProvider.future);
  final focusSessions = await ref
      .watch(focusRepositoryProvider)
      .completedSessionsBetween(from, to);

  final taskCompletions = [
    for (final task in tasks)
      if (task.isCompleted && task.completedAt != null) task.completedAt!,
  ];

  final habitInputs = [
    for (final history in habits)
      WeeklyHabitInput(
        title: history.habit.title,
        weekdays: history.habit.weekdays,
        restWeekdays: history.habit.restWeekdays,
        startDate: history.habit.startDate,
        completedDays: {
          for (final entry in history.entries)
            if (entry.value >=
                (history.habit.targetValue <= 0
                    ? 1
                    : history.habit.targetValue))
              AppDate.dateOnly(entry.date),
        },
        restDays: {
          for (final skip in history.skips) AppDate.dateOnly(skip.date),
        },
      ),
  ];

  final goalInputs = [
    for (final summary in goals)
      WeeklyGoalInput(
        title: summary.goal.title,
        progressPercent: summary.progress.percent,
        completedAt: summary.goal.completedAt,
        archivedAt: summary.goal.archivedAt,
        milestoneCompletedAt: [
          for (final milestone in summary.milestones)
            if (milestone.isCompleted && milestone.completedAt != null)
              milestone.completedAt!,
        ],
      ),
  ];

  return WeeklyReviewCalculator.compute(
    today: today,
    taskCompletions: taskCompletions,
    productivityDays: [
      for (final day in productivity)
        WeeklyProductivityDay(
          date: day.date,
          usefulHours: day.usefulHours,
          unproductiveHours: day.unproductiveHours,
        ),
    ],
    focusSessions: [
      for (final session in focusSessions)
        WeeklyFocusSession(
          startedAt: session.startedAt,
          seconds: session.elapsedSeconds,
        ),
    ],
    habits: habitInputs,
    goals: goalInputs,
    journalDates: [for (final entry in journal) entry.date],
  );
});

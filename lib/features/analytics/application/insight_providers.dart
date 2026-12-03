import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/providers/di_providers.dart';
import '../../../domain/insights_engine.dart';
import '../../goals/application/goal_providers.dart';
import '../../journal/application/weekly_review_providers.dart';
import '../../mood/application/mood_providers.dart';
import '../../productivity/application/productivity_providers.dart';
import '../../tasks/application/task_providers.dart';
import 'analytics_providers.dart';

/// Weekly goal completion ratios for the insights engine.
final goalCompletionProvider = FutureProvider<Map<GoalType, double>>((
  ref,
) async {
  final today = AppDate.today();
  // Depending on the reactive goal stream keeps this fresh after edits.
  await ref.watch(goalHistoryProvider.future);
  return ref
      .read(goalRepositoryProvider)
      .completionForRange(
        AppDate.addDays(today, -6),
        AppDate.addDays(today, 1),
      );
});

/// Rule-based, fully local insights. No external AI service is involved and the
/// UI labels them accordingly.
final insightsProvider = FutureProvider<List<Insight>>((ref) async {
  final today = AppDate.today();
  final percentages = await ref.watch(percentagesProvider.future);
  final moods = await ref.watch(moodDaysProvider.future);
  final goals = await ref.watch(goalCompletionProvider.future);
  final tasks = await ref.watch(taskListProvider(const TaskQuery()).future);
  final review = await ref.watch(weeklyReviewProvider.future);
  final goalHours = await ref
      .read(goalRepositoryProvider)
      .achievedHoursByType();

  int completedBetween(int fromOffset, int toOffset) {
    final from = AppDate.addDays(today, fromOffset);
    final to = AppDate.addDays(today, toOffset);
    return tasks.where((task) {
      final completedAt = task.completedAt;
      return task.isCompleted &&
          completedAt != null &&
          !completedAt.isBefore(from) &&
          completedAt.isBefore(to);
    }).length;
  }

  return InsightsEngine.generate(
    InsightsInput(
      dailyPercentages: percentages,
      moodProductivity: moodProductivityMap(moods, percentages),
      goalCompletion: goals,
      completedTasksLastWeek: completedBetween(-6, 1),
      completedTasksPreviousWeek: completedBetween(-13, -6),
      habitCompletionRate: review.habitScheduledSlots == 0
          ? null
          : review.habitCompletionRate,
      habitScheduledSlots: review.habitScheduledSlots,
      focusMinutesLastWeek: review.focusMinutes,
      focusMinutesPreviousWeek: review.previousFocusMinutes,
      journalDaysLastWeek: review.journalDays,
      goalHours: goalHours,
    ),
    today: today,
  );
});

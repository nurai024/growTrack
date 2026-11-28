import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/clock_providers.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/achievement_repository.dart';
import '../../../data/repositories/goal_repository.dart';
import '../../../data/repositories/mood_repository.dart';
import '../../../data/repositories/productivity_repository.dart';
import '../../../data/repositories/quote_repository.dart';
import '../../../domain/level_system.dart';
import '../../../domain/streak_calculator.dart';
import '../../goals/application/goal_providers.dart';
import '../../mood/application/mood_providers.dart';
import '../../productivity/application/productivity_providers.dart';
import '../../tasks/application/task_providers.dart';

/// One consistent snapshot so the dashboard has a single loading/error state.
class DashboardSnapshot {
  const DashboardSnapshot({
    required this.day,
    required this.percentage,
    required this.level,
    required this.usefulHours,
    required this.weekAverage,
    required this.monthAverage,
    required this.completedTasksToday,
    required this.openTasks,
    required this.mood,
    required this.goals,
    required this.streak,
    required this.productiveDays,
  });

  final DateTime day;
  final double percentage;
  final ProductivityLevel level;
  final double usefulHours;
  final double weekAverage;
  final double monthAverage;
  final int completedTasksToday;
  final int openTasks;
  final MoodDay? mood;
  final List<GoalWithProgress> goals;
  final StreakResult streak;
  final int productiveDays;

  bool get hasTrackedToday => percentage > 0;
}

final completedTasksTodayProvider = StreamProvider<int>((ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(taskRepositoryProvider)
      .watchCompletedBetween(today, AppDate.addDays(today, 1))
      .map((tasks) => tasks.length);
});

final dashboardProvider = FutureProvider<DashboardSnapshot>((ref) async {
  final today = ref.watch(todayProvider);
  final days = await ref.watch(productivityDaysProvider.future);
  final percentages = ProductivityRepository.dayPercentages(days);
  final completedToday = await ref.watch(completedTasksTodayProvider.future);
  final openTasks = await ref.watch(openTaskCountProvider.future);
  final mood = await ref.watch(moodDayProvider(today).future);
  final goals = await ref.watch(goalsForDayProvider(today).future);

  final streak = AchievementRepository.streakFor(percentages, today: today);

  ProductivityDay? todayRecord;
  for (final day in days) {
    if (AppDate.isSameDay(day.date, today)) todayRecord = day;
  }
  final percentage = todayRecord?.percentage ?? 0;

  return DashboardSnapshot(
    day: today,
    percentage: percentage,
    level: ProductivityLevel.forPercentage(percentage),
    usefulHours: todayRecord?.usefulHours ?? 0,
    weekAverage: _weekAverage(percentages, today),
    monthAverage: _monthAverage(days, today),
    completedTasksToday: completedToday,
    openTasks: openTasks,
    mood: mood,
    goals: goals,
    streak: streak,
    productiveDays: streak.totalProductiveDays,
  );
});

double _weekAverage(Map<DateTime, double> percentages, DateTime today) {
  final start = AppDate.startOfWeek(today);
  final values = <double>[];
  for (var index = 0; index < 7; index++) {
    final day = AppDate.addDays(start, index);
    final value = percentages[day];
    if (value != null) values.add(value);
  }
  if (values.isEmpty) return 0;
  return values.reduce((a, b) => a + b) / values.length;
}

double _monthAverage(List<ProductivityDay> days, DateTime today) {
  final values = days
      .where((day) => AppDate.isSameMonth(day.date, today) && day.isTracked)
      .map((day) => day.percentage)
      .toList();
  if (values.isEmpty) return 0;
  return values.reduce((a, b) => a + b) / values.length;
}

/// Network-backed quote. Kept separate so a failed request never blocks the
/// rest of the dashboard.
final dailyQuoteProvider = FutureProvider<DailyQuote>(
  (ref) => ref.watch(quoteRepositoryProvider).fetchQuote(),
);

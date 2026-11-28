import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/mood_repository.dart';
import '../../../data/repositories/productivity_repository.dart';
import '../../../domain/productivity_calculator.dart';
import '../../mood/application/mood_providers.dart';
import '../../productivity/application/productivity_providers.dart';

class WeeklyGrowthPoint {
  const WeeklyGrowthPoint({required this.label, required this.average});

  final String label;
  final double average;
}

/// Everything the analytics screen renders, computed from stored rows only.
class AnalyticsData {
  const AnalyticsData({
    required this.month,
    required this.average,
    required this.previousAverage,
    required this.growth,
    required this.bestDay,
    required this.worstDay,
    required this.totalUsefulHours,
    required this.totalUnproductiveHours,
    required this.completedTasks,
    required this.trackedDays,
    required this.mood,
    required this.percentageSeries,
    required this.usefulSeries,
    required this.weeklyGrowth,
  });

  final DateTime month;
  final double average;
  final double previousAverage;

  /// Null when the previous month has no records to compare against.
  final double? growth;
  final DailyMetric? bestDay;
  final DailyMetric? worstDay;
  final double totalUsefulHours;
  final double totalUnproductiveHours;
  final int completedTasks;
  final int trackedDays;
  final MoodStatistics mood;
  final List<DailyMetric> percentageSeries;
  final List<DailyMetric> usefulSeries;
  final List<WeeklyGrowthPoint> weeklyGrowth;

  bool get hasData => trackedDays > 0;
}

final tasksCompletedInMonthProvider = StreamProvider.family<int, DateTime>((
  ref,
  month,
) {
  final start = AppDate.startOfMonth(month);
  final end = DateTime(month.year, month.month + 1);
  return ref
      .watch(taskRepositoryProvider)
      .watchCompletedBetween(start, end)
      .map((tasks) => tasks.length);
});

final analyticsProvider = FutureProvider.family<AnalyticsData, DateTime>((
  ref,
  month,
) async {
  final targetMonth = AppDate.startOfMonth(month);
  final percentages = await ref.watch(percentagesProvider.future);
  final days = await ref.watch(productivityDaysProvider.future);
  final moods = await ref.watch(moodMonthProvider(targetMonth).future);
  final completedTasks = await ref.watch(
    tasksCompletedInMonthProvider(targetMonth).future,
  );

  final monthPercentages = {
    for (final entry in percentages.entries)
      if (AppDate.isSameMonth(entry.key, targetMonth)) entry.key: entry.value,
  };

  final trackedMetrics =
      monthPercentages.entries
          .map((entry) => DailyMetric(date: entry.key, value: entry.value))
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));

  final monthDays = days
      .where((day) => AppDate.isSameMonth(day.date, targetMonth))
      .toList();

  final previousMonth = DateTime(targetMonth.year, targetMonth.month - 1);
  final previousAverage = ProductivityCalculator.averageForMonth(
    percentages,
    previousMonth,
  );
  final average = ProductivityCalculator.averageForMonth(
    percentages,
    targetMonth,
  );

  return AnalyticsData(
    month: targetMonth,
    average: average,
    previousAverage: previousAverage,
    growth: ProductivityCalculator.growth(
      current: average,
      previous: previousAverage,
    ),
    bestDay: trackedMetrics.isEmpty
        ? null
        : ProductivityCalculator.bestDay(trackedMetrics),
    worstDay: trackedMetrics.isEmpty
        ? null
        : ProductivityCalculator.worstDay(trackedMetrics),
    totalUsefulHours: monthDays.fold<double>(
      0,
      (sum, day) => sum + day.usefulHours,
    ),
    totalUnproductiveHours: monthDays.fold<double>(
      0,
      (sum, day) => sum + day.unproductiveHours,
    ),
    completedTasks: completedTasks,
    trackedDays: trackedMetrics.length,
    mood: MoodStatistics.from(moods),
    percentageSeries: ProductivityCalculator.monthSeries(
      percentages,
      targetMonth,
    ),
    usefulSeries: _usefulSeries(monthDays, targetMonth),
    weeklyGrowth: _weeklyGrowth(percentages, targetMonth),
  );
});

List<DailyMetric> _usefulSeries(List<ProductivityDay> days, DateTime month) {
  final byDay = {
    for (final day in days) AppDate.dateOnly(day.date): day.usefulHours,
  };
  return List<DailyMetric>.generate(AppDate.daysInMonth(month), (index) {
    final date = DateTime(month.year, month.month, index + 1);
    final value = byDay[date];
    return DailyMetric(date: date, value: value ?? 0, hasData: value != null);
  });
}

List<WeeklyGrowthPoint> _weeklyGrowth(
  Map<DateTime, double> percentages,
  DateTime month,
) {
  final points = <WeeklyGrowthPoint>[];
  var weekStart = AppDate.startOfWeek(DateTime(month.year, month.month, 1));
  final monthEnd = DateTime(month.year, month.month + 1, 0);
  var index = 1;
  while (!weekStart.isAfter(monthEnd)) {
    final values = <double>[];
    for (var offset = 0; offset < 7; offset++) {
      final day = AppDate.addDays(weekStart, offset);
      final value = percentages[day];
      if (value != null && AppDate.isSameMonth(day, month)) values.add(value);
    }
    points.add(
      WeeklyGrowthPoint(
        label: 'W$index',
        average: ProductivityCalculator.average(values),
      ),
    );
    weekStart = AppDate.addDays(weekStart, 7);
    index++;
  }
  return points;
}

/// Mood vs average productivity, used by the rule-based insight generator.
Map<MoodType, double> moodProductivityMap(
  List<MoodDay> moods,
  Map<DateTime, double> percentages,
) {
  final buckets = <MoodType, List<double>>{};
  for (final mood in moods) {
    final value = percentages[AppDate.dateOnly(mood.date)];
    if (value == null) continue;
    buckets.putIfAbsent(mood.mood, () => []).add(value);
  }
  return {
    for (final entry in buckets.entries)
      entry.key: ProductivityCalculator.average(entry.value),
  };
}

String monthLabel(DateTime month) => Formatters.monthYear(month);

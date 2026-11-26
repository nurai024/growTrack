import '../core/utils/app_date.dart';

/// A single day/value pair used by charts and statistics.
class DailyMetric {
  const DailyMetric({required this.date, required this.value});

  final DateTime date;
  final double value;
}

/// All productivity arithmetic lives here so it can be unit tested without a
/// database, a widget or a network connection.
abstract final class ProductivityCalculator {
  /// (useful / total) * 100, guarding against division by zero.
  ///
  /// Returns 0 when no time has been tracked at all, and clamps to 0..100.
  static double percentage({
    required double usefulHours,
    required double unproductiveHours,
  }) {
    final total = usefulHours + unproductiveHours;
    if (total <= 0) return 0;
    final value = (usefulHours / total) * 100;
    return value.clamp(0, 100).toDouble();
  }

  static double totalTracked({
    required double usefulHours,
    required double unproductiveHours,
  }) =>
      usefulHours + unproductiveHours;

  /// Mean of the supplied percentages; 0 for an empty input.
  static double average(Iterable<double> percentages) {
    if (percentages.isEmpty) return 0;
    final sum = percentages.fold<double>(0, (total, value) => total + value);
    return sum / percentages.length;
  }

  /// Relative growth between two periods.
  ///
  /// A previous value of 0 yields 100% when the current value is positive and
  /// 0% when both are zero, which avoids an infinite result.
  static double growth({
    required double current,
    required double previous,
  }) {
    if (previous <= 0) return current > 0 ? 100 : 0;
    return ((current - previous) / previous) * 100;
  }

  /// Average of the seven days starting at [weekStart]. Days without a record
  /// are excluded rather than counted as zero so a single missed day does not
  /// destroy the weekly number.
  static double averageForWeek(
    Map<DateTime, double> dailyPercentages,
    DateTime weekStart,
  ) {
    final start = AppDate.startOfWeek(weekStart);
    final values = <double>[];
    for (var index = 0; index < 7; index++) {
      final day = AppDate.addDays(start, index);
      final value = dailyPercentages[AppDate.dateOnly(day)];
      if (value != null) values.add(value);
    }
    return average(values);
  }

  static double averageForMonth(
    Map<DateTime, double> dailyPercentages,
    DateTime month,
  ) {
    final values = dailyPercentages.entries
        .where((entry) => AppDate.isSameMonth(entry.key, month))
        .map((entry) => entry.value);
    return average(values);
  }

  /// Ordered series for a single calendar month, including zero-value days so
  /// a chart shows the real shape of the month.
  static List<DailyMetric> monthSeries(
    Map<DateTime, double> dailyPercentages,
    DateTime month,
  ) {
    final days = AppDate.daysInMonth(month);
    return List<DailyMetric>.generate(days, (index) {
      final day = DateTime(month.year, month.month, index + 1);
      return DailyMetric(
        date: day,
        value: dailyPercentages[day] ?? 0,
      );
    });
  }

  /// Seven day rolling series ending today.
  static List<DailyMetric> weekSeries(
    Map<DateTime, double> dailyPercentages,
    DateTime today,
  ) {
    final start = AppDate.startOfWeek(today);
    return List<DailyMetric>.generate(7, (index) {
      final day = AppDate.addDays(start, index);
      return DailyMetric(date: day, value: dailyPercentages[day] ?? 0);
    });
  }

  static DailyMetric? bestDay(Iterable<DailyMetric> metrics) {
    DailyMetric? best;
    for (final metric in metrics) {
      if (best == null || metric.value > best.value) best = metric;
    }
    return best;
  }

  static DailyMetric? worstDay(Iterable<DailyMetric> metrics) {
    DailyMetric? worst;
    for (final metric in metrics) {
      if (worst == null || metric.value < worst.value) worst = metric;
    }
    return worst;
  }
}

import '../core/utils/app_date.dart';

/// A single day/value pair used by charts and statistics.
///
/// [hasData] distinguishes a day without a record from a day whose tracked
/// value really is zero. Charts use it to leave a gap instead of drawing a
/// false zero.
class DailyMetric {
  const DailyMetric({
    required this.date,
    required this.value,
    this.hasData = true,
  });

  final DateTime date;
  final double value;
  final bool hasData;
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
  }) => usefulHours + unproductiveHours;

  /// Mean of the supplied percentages; 0 for an empty input.
  static double average(Iterable<double> percentages) {
    if (percentages.isEmpty) return 0;
    final sum = percentages.fold<double>(0, (total, value) => total + value);
    return sum / percentages.length;
  }

  /// Relative growth between two periods.
  ///
  /// Returns null when there is no previous baseline, because growth from zero
  /// is undefined and reporting +100% would invent a trend that the data does
  /// not support. Callers must show a "no comparison yet" state instead.
  static double? growth({required double current, required double previous}) {
    if (previous <= 0) return null;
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

  /// Ordered series for a single calendar month. Every day in the month is
  /// present so the axis is stable, and `hasData` records whether that day
  /// actually had a tracked entry.
  static List<DailyMetric> monthSeries(
    Map<DateTime, double> dailyPercentages,
    DateTime month,
  ) {
    final days = AppDate.daysInMonth(month);
    return List<DailyMetric>.generate(days, (index) {
      final day = DateTime(month.year, month.month, index + 1);
      final value = dailyPercentages[day];
      return DailyMetric(date: day, value: value ?? 0, hasData: value != null);
    });
  }

  /// Seven day rolling series ending today, with gaps kept for missing days.
  static List<DailyMetric> weekSeries(
    Map<DateTime, double> dailyPercentages,
    DateTime today,
  ) {
    final start = AppDate.startOfWeek(today);
    return List<DailyMetric>.generate(7, (index) {
      final day = AppDate.addDays(start, index);
      final value = dailyPercentages[day];
      return DailyMetric(date: day, value: value ?? 0, hasData: value != null);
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

import '../core/utils/app_date.dart';

/// Result of a streak calculation.
class StreakResult {
  const StreakResult({
    required this.current,
    required this.longest,
    required this.weekly,
    required this.monthly,
    required this.totalProductiveDays,
  });

  static const empty = StreakResult(
    current: 0,
    longest: 0,
    weekly: 0,
    monthly: 0,
    totalProductiveDays: 0,
  );

  /// Consecutive productive days ending today (or yesterday if today has not
  /// been tracked yet, so an unfinished day never looks like a broken streak).
  final int current;

  /// Longest run of consecutive productive days on record.
  final int longest;

  /// Consecutive weeks containing at least one productive day.
  final int weekly;

  /// Consecutive months containing at least one productive day.
  final int monthly;

  final int totalProductiveDays;

  @override
  String toString() =>
      'StreakResult(current: $current, longest: $longest, weekly: $weekly, '
      'monthly: $monthly, total: $totalProductiveDays)';
}

/// Streak arithmetic. Input is the set of days that reached the "productive"
/// threshold, so this class stays independent of the database.
abstract final class StreakCalculator {
  static StreakResult compute(
    Set<DateTime> productiveDays, {
    DateTime? today,
    int weeklyGoal = 1,
  }) {
    if (productiveDays.isEmpty) return StreakResult.empty;

    final days = productiveDays.map(AppDate.dateOnly).toSet();
    final reference = AppDate.dateOnly(today ?? DateTime.now());

    final sorted = days.toList()..sort();
    var longest = 1;
    var run = 1;
    for (var index = 1; index < sorted.length; index++) {
      final gap = sorted[index].difference(sorted[index - 1]).inDays;
      if (gap == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > longest) longest = run;
    }

    // Current streak: walk backwards from today, allowing today to be missing.
    var cursor = days.contains(reference)
        ? reference
        : AppDate.addDays(reference, -1);
    var current = 0;
    while (days.contains(cursor)) {
      current++;
      cursor = AppDate.addDays(cursor, -1);
    }

    return StreakResult(
      current: current,
      longest: longest,
      weekly: _weeklyStreak(days, reference, weeklyGoal),
      monthly: _monthlyStreak(days, reference),
      totalProductiveDays: days.length,
    );
  }

  /// Counts consecutive weeks (including the current one) that contain at
  /// least [weeklyGoal] productive days.
  static int _weeklyStreak(
    Set<DateTime> days,
    DateTime reference,
    int weeklyGoal,
  ) {
    final perWeek = <DateTime, int>{};
    for (final day in days) {
      final week = AppDate.startOfWeek(day);
      perWeek[week] = (perWeek[week] ?? 0) + 1;
    }

    var streak = 0;
    var week = AppDate.startOfWeek(reference);
    // The current week is still in progress, so it only breaks the streak if
    // it can no longer reach the goal.
    if ((perWeek[week] ?? 0) < weeklyGoal) {
      week = AppDate.addDays(week, -7);
    }
    while ((perWeek[week] ?? 0) >= weeklyGoal) {
      streak++;
      week = AppDate.addDays(week, -7);
    }
    return streak;
  }

  static int _monthlyStreak(Set<DateTime> days, DateTime reference) {
    final perMonth = <String, int>{};
    for (final day in days) {
      final key = '${day.year}-${day.month}';
      perMonth[key] = (perMonth[key] ?? 0) + 1;
    }

    var streak = 0;
    var year = reference.year;
    var month = reference.month;
    if ((perMonth['$year-$month'] ?? 0) < 1) {
      month--;
      if (month == 0) {
        month = 12;
        year--;
      }
    }
    while ((perMonth['$year-$month'] ?? 0) >= 1) {
      streak++;
      month--;
      if (month == 0) {
        month = 12;
        year--;
      }
    }
    return streak;
  }
}

/// How a single day should be shown for a habit.
enum HabitDayStatus {
  /// Required, completed and therefore part of the streak.
  done,

  /// Required, a measurable value was logged but the target was not reached.
  partial,

  /// Required, the day is over and nothing was logged.
  missed,

  /// Explicit rest/recovery day. Excluded from the streak, never counted done.
  rest,

  /// Planned rest weekday or not part of the schedule.
  notScheduled,

  /// Today (or a future day), still open.
  upcoming,
}

/// Aggregated habit numbers. All values are derived from stored entries and
/// explicit rest days; nothing is synthesised.
class HabitStats {
  const HabitStats({
    required this.currentStreak,
    required this.longestStreak,
    required this.completedDays,
    required this.requiredDays,
    required this.restDays,
    required this.weeklyRate,
    required this.monthlyRate,
  });

  static const empty = HabitStats(
    currentStreak: 0,
    longestStreak: 0,
    completedDays: 0,
    requiredDays: 0,
    restDays: 0,
    weeklyRate: 0,
    monthlyRate: 0,
  );

  final int currentStreak;
  final int longestStreak;
  final int completedDays;

  /// Required days elapsed in the measured window (excludes rest days and
  /// weekdays that are not part of the schedule).
  final int requiredDays;
  final int restDays;
  final double weeklyRate;
  final double monthlyRate;
}

/// Pure streak and completion statistics for a habit schedule.
///
/// A required weekday that is explicitly marked as a rest/recovery day is
/// skipped instead of breaking the streak, and it is never reported as done.
/// That keeps recovery honest: users can forgive a missed day, but the
/// completion count only grows when they actually logged the habit.
abstract final class HabitStatsCalculator {
  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static bool _isScheduled(int weekdays, DateTime day) {
    final bit = 1 << (day.weekday - 1);
    return weekdays & bit != 0;
  }

  static bool _isRestWeekday(int restWeekdays, DateTime day) {
    final bit = 1 << (day.weekday - 1);
    return restWeekdays & bit != 0;
  }

  /// Completion is `value >= target`. A zero target means "any value > 0",
  /// which keeps a misconfigured target from marking every day complete.
  static bool isComplete(double value, double target) {
    if (target <= 0) return value > 0;
    return value >= target;
  }

  static HabitDayStatus statusFor({
    required DateTime day,
    required DateTime today,
    required int weekdays,
    required int restWeekdays,
    required Set<DateTime> completedDays,
    required Set<DateTime> restDays,
    required Set<DateTime> partialDays,
  }) {
    final date = _day(day);
    final current = _day(today);
    if (date.isAfter(current)) return HabitDayStatus.upcoming;
    if (restDays.contains(date) || _isRestWeekday(restWeekdays, date)) {
      return HabitDayStatus.rest;
    }
    if (!_isScheduled(weekdays, date)) return HabitDayStatus.notScheduled;
    if (completedDays.contains(date)) return HabitDayStatus.done;
    if (partialDays.contains(date)) {
      return date == current ? HabitDayStatus.partial : HabitDayStatus.missed;
    }
    return date == current ? HabitDayStatus.upcoming : HabitDayStatus.missed;
  }

  static HabitStats compute({
    required Set<DateTime> completedDays,
    required Set<DateTime> partialDays,
    required Set<DateTime> restDays,
    required int weekdays,
    required int restWeekdays,
    required DateTime today,
    required DateTime startDate,
    int windowDays = 365,
  }) {
    final current = _day(today);
    final start = _day(startDate).isAfter(current) ? current : _day(startDate);
    final earliest = current.subtract(Duration(days: windowDays - 1));
    final from = start.isAfter(earliest) ? start : earliest;

    var currentStreak = 0;
    var longest = 0;
    var running = 0;
    var completedDaysCount = 0;
    var requiredDays = 0;
    var restDaysCount = 0;

    // Forward pass computes the longest run and window counters; the backward
    // pass computes the live streak from today.
    for (
      var day = from;
      !day.isAfter(current);
      day = day.add(const Duration(days: 1))
    ) {
      final isRest =
          restDays.contains(day) || _isRestWeekday(restWeekdays, day);
      if (isRest) {
        if (restDays.contains(day)) restDaysCount++;
        continue;
      }
      if (!_isScheduled(weekdays, day)) continue;
      requiredDays++;
      if (completedDays.contains(day)) {
        completedDaysCount++;
        running++;
        if (running > longest) longest = running;
      } else {
        // Today is still open, so it neither extends nor breaks the streak.
        if (day != current) running = 0;
      }
    }

    for (
      var day = current;
      !day.isBefore(from);
      day = day.subtract(const Duration(days: 1))
    ) {
      final isRest =
          restDays.contains(day) || _isRestWeekday(restWeekdays, day);
      if (isRest || !_isScheduled(weekdays, day)) continue;
      if (completedDays.contains(day)) {
        currentStreak++;
        continue;
      }
      // Today (and a partial today) does not break an existing streak yet.
      if (day == current) continue;
      break;
    }

    final weekStart = current.subtract(const Duration(days: 6));
    final monthStart = DateTime(current.year, current.month, 1);
    final weekly = _rate(
      from: weekStart,
      to: current,
      completedDays: completedDays,
      restDays: restDays,
      weekdays: weekdays,
      restWeekdays: restWeekdays,
    );
    final monthly = _rate(
      from: monthStart,
      to: current,
      completedDays: completedDays,
      restDays: restDays,
      weekdays: weekdays,
      restWeekdays: restWeekdays,
    );

    return HabitStats(
      currentStreak: currentStreak,
      longestStreak: longest,
      completedDays: completedDaysCount,
      requiredDays: requiredDays,
      restDays: restDaysCount,
      weeklyRate: weekly,
      monthlyRate: monthly,
    );
  }

  static double _rate({
    required DateTime from,
    required DateTime to,
    required Set<DateTime> completedDays,
    required Set<DateTime> restDays,
    required int weekdays,
    required int restWeekdays,
  }) {
    var required = 0;
    var done = 0;
    for (
      var day = from;
      !day.isAfter(to);
      day = day.add(const Duration(days: 1))
    ) {
      if (restDays.contains(day) || _isRestWeekday(restWeekdays, day)) continue;
      if (!_isScheduled(weekdays, day)) continue;
      required++;
      if (completedDays.contains(day)) done++;
    }
    if (required == 0) return 0;
    return done / required;
  }

  /// Dates for the heatmap, oldest first, ending today.
  static List<DateTime> heatmapDays(DateTime today, {int weeks = 12}) {
    final current = _day(today);
    final days = <DateTime>[];
    final start = current.subtract(Duration(days: weeks * 7 - 1));
    for (
      var day = start;
      !day.isAfter(current);
      day = day.add(const Duration(days: 1))
    ) {
      days.add(day);
    }
    return days;
  }

  /// Completion ratio for a day, used to shade the heatmap. Rest days return
  /// null so the UI can render them differently instead of pretending they are
  /// zeros.
  static double? heatValue({
    required DateTime day,
    required HabitDayStatus status,
    required double value,
    required double target,
  }) {
    switch (status) {
      case HabitDayStatus.done:
        return 1;
      case HabitDayStatus.partial:
        return target <= 0 ? 0 : (value / target).clamp(0, 1);
      case HabitDayStatus.missed:
        return 0;
      case HabitDayStatus.rest:
      case HabitDayStatus.notScheduled:
      case HabitDayStatus.upcoming:
        return null;
    }
  }

  static Set<DateTime> datesOf(Iterable<DateTime> values) =>
      values.map(_day).toSet();
}

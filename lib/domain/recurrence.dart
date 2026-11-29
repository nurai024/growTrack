import '../core/constants/enums.dart';
import '../core/utils/app_date.dart';

/// Pure recurrence arithmetic, kept independent of Drift so every rule can be
/// unit tested without a database.
///
/// Weekday masks use bit 0 for Monday through bit 6 for Sunday.
class RecurrenceRule {
  const RecurrenceRule({
    required this.kind,
    this.interval = 1,
    this.weekdays = 0,
    this.endDate,
    this.mode = RecurrenceMode.scheduled,
  });

  static const RecurrenceRule none = RecurrenceRule(kind: RecurrenceKind.none);

  final RecurrenceKind kind;
  final int interval;
  final int weekdays;
  final DateTime? endDate;
  final RecurrenceMode mode;

  /// Upper bound for one sweep. Keeps a bad interval or a huge window from
  /// turning generation into an infinite loop.
  static const int maxOccurrences = 400;

  bool get isRecurring => kind != RecurrenceKind.none;

  bool get generatesAhead => isRecurring && mode == RecurrenceMode.scheduled;

  bool get repeatsAfterCompletion =>
      isRecurring && mode == RecurrenceMode.afterCompletion;

  int get safeInterval => interval < 1 ? 1 : interval;

  List<String> get selectedWeekdays => [
    for (var weekday = 1; weekday <= 7; weekday++)
      if (includesWeekday(weekdays, weekday)) weekdayLabels[weekday - 1],
  ];

  /// Human readable summary used on task cards and the detail screen.
  String get description {
    final base = switch (kind) {
      RecurrenceKind.none => 'Does not repeat',
      RecurrenceKind.daily =>
        safeInterval == 1 ? 'Every day' : 'Every $safeInterval days',
      RecurrenceKind.weekly =>
        safeInterval == 1 ? 'Every week' : 'Every $safeInterval weeks',
      RecurrenceKind.custom =>
        safeInterval == 1
            ? 'Every week on ${selectedWeekdays.join(', ')}'
            : 'Every $safeInterval weeks on ${selectedWeekdays.join(', ')}',
      RecurrenceKind.monthly =>
        safeInterval == 1 ? 'Every month' : 'Every $safeInterval months',
    };
    final modeLabel = repeatsAfterCompletion ? ' · after completion' : '';
    final endLabel = endDate == null
        ? ''
        : ' · until ${endDate!.day}/${endDate!.month}/${endDate!.year}';
    return '$base$modeLabel$endLabel';
  }

  static int weekdayBit(int weekday) => 1 << (weekday - 1);

  static bool includesWeekday(int mask, int weekday) =>
      mask & weekdayBit(weekday) != 0;

  /// Calendar-day difference that ignores DST offsets (a 23-hour day must
  /// still count as one day).
  static int _daysBetween(DateTime later, DateTime earlier) => DateTime.utc(
    later.year,
    later.month,
    later.day,
  ).difference(DateTime.utc(earlier.year, earlier.month, earlier.day)).inDays;

  static const List<String> weekdayLabels = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  /// Sorted, unique occurrence dates in `[from, to]`, clamped by [endDate].
  ///
  /// The anchor is the first occurrence of the series; callers prevent it from
  /// being duplicated by storing generated rows with a unique
  /// `(source, dueDate)` pair.
  List<DateTime> occurrences({
    required DateTime anchor,
    required DateTime from,
    required DateTime to,
  }) {
    if (!generatesAhead) return const [];
    return scheduleDates(anchor: anchor, from: from, to: to);
  }

  /// Occurrence calculation without considering the generation mode. Used by
  /// after-completion recurrences, which ask for "the next date after this
  /// one" rather than for a window.
  List<DateTime> scheduleDates({
    required DateTime anchor,
    required DateTime from,
    required DateTime to,
  }) {
    if (!isRecurring) return const [];
    final anchorDay = AppDate.dateOnly(anchor);
    final start = AppDate.dateOnly(from);
    final requestedEnd = AppDate.dateOnly(to);
    final end = endDate == null
        ? requestedEnd
        : (AppDate.dateOnly(endDate!).isBefore(requestedEnd)
              ? AppDate.dateOnly(endDate!)
              : requestedEnd);
    if (end.isBefore(start)) return const [];

    final dates = <DateTime>[];
    switch (kind) {
      case RecurrenceKind.none:
        return const [];
      case RecurrenceKind.daily:
        final offset = _daysBetween(start, anchorDay);
        var step = offset <= 0 ? 0 : (offset / safeInterval).ceil();
        while (true) {
          final date = DateTime(
            anchorDay.year,
            anchorDay.month,
            anchorDay.day + step * safeInterval,
          );
          if (date.isAfter(end) || dates.length >= maxOccurrences) break;
          if (!date.isBefore(start) && !date.isBefore(anchorDay)) {
            dates.add(date);
          }
          step++;
        }
      case RecurrenceKind.weekly:
      case RecurrenceKind.custom:
        final mask = weekdays == 0 ? weekdayBit(anchorDay.weekday) : weekdays;
        final firstWeek = AppDate.startOfWeek(anchorDay);
        final weeksUntilStart = _daysBetween(start, firstWeek) ~/ 7;
        var week = weeksUntilStart < 0 ? 0 : weeksUntilStart;
        // Align the first considered week to the interval grid.
        week = (week ~/ safeInterval) * safeInterval;
        while (dates.length < maxOccurrences) {
          final weekStart = DateTime(
            firstWeek.year,
            firstWeek.month,
            firstWeek.day + week * 7,
          );
          if (weekStart.isAfter(end)) break;
          for (var weekday = 1; weekday <= 7; weekday++) {
            if (!includesWeekday(mask, weekday)) continue;
            final date = DateTime(
              weekStart.year,
              weekStart.month,
              weekStart.day + weekday - 1,
            );
            if (date.isBefore(anchorDay) || date.isBefore(start)) continue;
            if (date.isAfter(end)) break;
            dates.add(date);
            if (dates.length >= maxOccurrences) break;
          }
          week += safeInterval;
        }
      case RecurrenceKind.monthly:
        final monthOffset =
            (start.year - anchorDay.year) * 12 +
            (start.month - anchorDay.month);
        var step = monthOffset <= 0 ? 0 : (monthOffset / safeInterval).ceil();
        while (true) {
          final month = DateTime(
            anchorDay.year,
            anchorDay.month + step * safeInterval,
          );
          final day = anchorDay.day.clamp(1, AppDate.daysInMonth(month));
          final date = DateTime(month.year, month.month, day);
          if (date.isAfter(end) || dates.length >= maxOccurrences) break;
          if (!date.isBefore(start) && !date.isBefore(anchorDay)) {
            dates.add(date);
          }
          step++;
        }
    }

    final unique = {for (final date in dates) AppDate.isoDay(date): date};
    final sorted = unique.values.toList()..sort();
    return sorted;
  }

  /// The first occurrence strictly after [after], or null when the series has
  /// ended. Used by repeat-after-completion mode.
  DateTime? nextAfter(DateTime after, {required DateTime anchor}) {
    final from = AppDate.addDays(after, 1);
    final to = AppDate.addDays(from, 366 * 2);
    final dates = scheduleDates(anchor: anchor, from: from, to: to);
    return dates.isEmpty ? null : dates.first;
  }

  /// Convenience constructor from the flat database columns.
  factory RecurrenceRule.fromColumns({
    required RecurrenceKind kind,
    required int interval,
    required int weekdays,
    required DateTime? endDate,
    required RecurrenceMode mode,
  }) {
    return RecurrenceRule(
      kind: kind,
      interval: interval,
      weekdays: weekdays,
      endDate: endDate,
      mode: mode,
    );
  }
}

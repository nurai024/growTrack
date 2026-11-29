/// Helpers for planner times, stored as minutes from local midnight.
///
/// Kept free of Flutter types so repositories and tests can format and compare
/// times without a widget binding.
abstract final class MinuteTime {
  static const int minutesPerDay = 24 * 60;

  static String format(int minuteOfDay) {
    final clamped = minuteOfDay.clamp(0, minutesPerDay);
    final hour = clamped ~/ 60;
    final minute = clamped % 60;
    return '${hour.toString().padLeft(2, '0')}:'
        '${minute.toString().padLeft(2, '0')}';
  }

  static String formatRange(int start, int end) =>
      '${format(start)}–${format(end)}';

  static int fromParts(int hour, int minute) =>
      (hour * 60 + minute).clamp(0, minutesPerDay);

  /// Converts a minute-of-day into a real local DateTime on [day]. Handles DST
  /// safely because the platform resolves the local wall-clock time.
  static DateTime onDay(DateTime day, int minuteOfDay) {
    final clamped = minuteOfDay.clamp(0, minutesPerDay);
    return DateTime(day.year, day.month, day.day, clamped ~/ 60, clamped % 60);
  }

  /// Parses "HH:mm"; returns null for invalid or out-of-range values.
  static int? tryParse(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return fromParts(hour, minute);
  }

  static int roundedToQuarter(int minuteOfDay) {
    final value = ((minuteOfDay / 15).round() * 15).clamp(0, minutesPerDay);
    return value;
  }
}

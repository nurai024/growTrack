/// Date helpers. All persisted dates are normalised to midnight local time so
/// that one calendar day maps to exactly one database row.
abstract final class AppDate {
  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime today() => dateOnly(DateTime.now());

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  static DateTime startOfWeek(DateTime value) {
    final day = dateOnly(value);
    return day.subtract(Duration(days: day.weekday - DateTime.monday));
  }

  static DateTime startOfMonth(DateTime value) =>
      DateTime(value.year, value.month);

  static DateTime endOfMonth(DateTime value) =>
      DateTime(value.year, value.month + 1, 0);

  static int daysInMonth(DateTime value) => endOfMonth(value).day;

  /// Inclusive list of days between [from] and [to].
  static List<DateTime> daysBetween(DateTime from, DateTime to) {
    final start = dateOnly(from);
    final end = dateOnly(to);
    final days = end.difference(start).inDays;
    if (days < 0) return const [];
    return List<DateTime>.generate(
      days + 1,
      (index) => start.add(Duration(days: index)),
    );
  }

  static DateTime addDays(DateTime value, int days) =>
      dateOnly(value).add(Duration(days: days));

  static String isoDay(DateTime value) {
    final day = dateOnly(value);
    final month = day.month.toString().padLeft(2, '0');
    final date = day.day.toString().padLeft(2, '0');
    return '${day.year}-$month-$date';
  }

  static DateTime? tryParseIsoDay(String value) {
    try {
      final parts = value.split('-');
      if (parts.length != 3) return null;
      return DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      );
    } on FormatException {
      return null;
    }
  }

  /// Relative label used across list and detail screens.
  static String relativeLabel(DateTime date, {DateTime? now}) {
    final todayDate = dateOnly(now ?? DateTime.now());
    final target = dateOnly(date);
    final diff = target.difference(todayDate).inDays;
    return switch (diff) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      < 0 => '${-diff} days ago',
      _ => 'In $diff days',
    };
  }
}

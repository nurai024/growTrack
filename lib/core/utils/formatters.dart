import 'package:intl/intl.dart';

/// Formatting helpers shared by every feature.
abstract final class Formatters {
  static final DateFormat _dayMonth = DateFormat('d MMM');
  static final DateFormat _dayMonthYear = DateFormat('d MMM yyyy');
  static final DateFormat _weekday = DateFormat('EEEE');
  static final DateFormat _weekdayShort = DateFormat('EEE');
  static final DateFormat _monthYear = DateFormat('MMMM yyyy');
  static final DateFormat _time = DateFormat('HH:mm');
  static final DateFormat _fullDate = DateFormat('EEEE, d MMMM yyyy');

  static String dayMonth(DateTime value) => _dayMonth.format(value);
  static String dayMonthYear(DateTime value) => _dayMonthYear.format(value);
  static String weekday(DateTime value) => _weekday.format(value);
  static String weekdayShort(DateTime value) => _weekdayShort.format(value);
  static String monthYear(DateTime value) => _monthYear.format(value);
  static String time(DateTime value) => _time.format(value);
  static String fullDate(DateTime value) => _fullDate.format(value);

  /// Trims trailing zeros: 2.0 -> "2", 1.50 -> "1.5".
  static String hours(double value) {
    final text = value.toStringAsFixed(2);
    return text
        .replaceAll(RegExp(r'0$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  static String hoursShort(double value) => '${hours(value)}h';

  static String percent(double value, {int decimals = 0}) =>
      '${value.toStringAsFixed(decimals)}%';

  static String signedPercent(double value, {int decimals = 0}) {
    final sign = value > 0 ? '+' : '';
    return '$sign${value.toStringAsFixed(decimals)}%';
  }
}

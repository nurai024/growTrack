import '../core/utils/app_date.dart';

/// Guided reflection prompts.
///
/// Prompts are chosen deterministically from the date, so reopening the same
/// day or week shows the same prompt and the journal stays coherent across
/// devices without storing anything extra.
abstract final class ReflectionPrompts {
  static const List<String> daily = [
    'What is one small win I can be proud of today?',
    'Where did I spend energy that did not serve me?',
    'What would I tell a friend who had my exact day?',
    'Which moment today do I want to remember a year from now?',
    'What did I avoid, and what was I protecting?',
    'Who made today easier, and how can I thank them?',
    'What is one thing I now know that I did not know this morning?',
  ];

  static const List<String> weekly = [
    'What went better than expected this week?',
    'Which habit carried me, and which one needs a smaller version?',
    'What did I learn about how I focus best?',
    'What am I carrying into next week that I could put down?',
    'Which goal needs one concrete next step?',
    'Where did I show up for myself this week?',
  ];

  static String forDay(DateTime day) =>
      daily[_ordinal(day) % daily.length];

  static String forWeek(DateTime weekStart) =>
      weekly[(_ordinal(AppDate.startOfWeek(weekStart)) ~/ 7) % weekly.length];

  /// Whole days since the Unix epoch, used as a stable rotation index.
  static int _ordinal(DateTime value) {
    final day = AppDate.dateOnly(value);
    return DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }
}

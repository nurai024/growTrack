import '../core/constants/enums.dart';
import '../core/utils/app_date.dart';
import 'productivity_calculator.dart';

/// Tone drives the colour/icon used when the insight is rendered.
enum InsightTone { positive, warning, tip, neutral }

class Insight {
  const Insight({
    required this.id,
    required this.title,
    required this.message,
    required this.tone,
  });

  final String id;
  final String title;
  final String message;
  final InsightTone tone;
}

/// Input for the rule-based insight generator.
class InsightsInput {
  const InsightsInput({
    required this.dailyPercentages,
    this.moodProductivity = const {},
    this.goalCompletion = const {},
    this.completedTasksLastWeek = 0,
    this.completedTasksPreviousWeek = 0,
    this.habitCompletionRate,
    this.habitScheduledSlots = 0,
    this.focusMinutesLastWeek = 0,
    this.focusMinutesPreviousWeek = 0,
    this.journalDaysLastWeek = 0,
    this.goalHours = const {},
  });

  final Map<DateTime, double> dailyPercentages;

  /// Average productivity per mood.
  final Map<MoodType, double> moodProductivity;

  /// 0..1 completion ratio per goal type for the current week.
  final Map<GoalType, double> goalCompletion;

  final int completedTasksLastWeek;
  final int completedTasksPreviousWeek;

  /// 0..1 share of scheduled habit days completed this week. Null when the
  /// user has no scheduled habits, which must not read as a 0% failure.
  final double? habitCompletionRate;
  final int habitScheduledSlots;
  final int focusMinutesLastWeek;
  final int focusMinutesPreviousWeek;

  /// Days journaled in the last seven days.
  final int journalDaysLastWeek;

  /// Total hours logged per daily goal type, used for study/reading balance.
  final Map<GoalType, double> goalHours;
}

/// Generates human readable recommendations from real stored statistics.
///
/// This is deliberately rule-based statistics, not machine learning, and the UI
/// labels it as such.
abstract final class InsightsEngine {
  static const int _minimumDays = 3;

  static List<Insight> generate(InsightsInput input, {DateTime? today}) {
    final reference = AppDate.dateOnly(today ?? DateTime.now());
    final insights = <Insight>[];

    final recent = _window(input.dailyPercentages, reference, 28);
    if (recent.length < _minimumDays) {
      return const [
        Insight(
          id: 'need_data',
          title: 'Not enough data yet',
          message:
              'Track your hours for a few more days and personalised insights '
              'will appear here.',
          tone: InsightTone.neutral,
        ),
      ];
    }

    _bestWeekday(recent, insights);
    _weekdayVsWeekend(recent, insights);
    _weekTrend(input.dailyPercentages, reference, insights);
    _consistency(input.dailyPercentages, reference, insights);
    _moodCorrelation(input.moodProductivity, insights);
    _goals(input.goalCompletion, insights);
    _tasks(
      input.completedTasksLastWeek,
      input.completedTasksPreviousWeek,
      insights,
    );
    _habits(input, insights);
    _focus(input, insights);
    _journal(input, insights);
    _learning(input, insights);

    return insights;
  }

  static void _habits(InsightsInput input, List<Insight> out) {
    final rate = input.habitCompletionRate;
    if (rate == null || input.habitScheduledSlots == 0) return;
    if (rate >= 0.8) {
      out.add(
        Insight(
          id: 'habits_strong',
          title: 'Your habits are holding',
          message:
              'You completed ${(rate * 100).round()}% of '
              '${input.habitScheduledSlots} scheduled habit days this week. '
              'Rest days are excluded, so this is real consistency.',
          tone: InsightTone.positive,
        ),
      );
      return;
    }
    if (rate <= 0.4) {
      out.add(
        Insight(
          id: 'habits_gentle',
          title: 'Try a smaller habit version',
          message:
              'You completed ${(rate * 100).round()}% of scheduled habit days. '
              'Shrinking the target for one habit usually restarts the chain.',
          tone: InsightTone.tip,
        ),
      );
    }
  }

  static void _focus(InsightsInput input, List<Insight> out) {
    final last = input.focusMinutesLastWeek;
    final previous = input.focusMinutesPreviousWeek;
    if (last == 0 && previous == 0) return;

    if (previous == 0) {
      out.add(
        Insight(
          id: 'focus_baseline',
          title: 'Focus baseline set',
          message:
              'You logged $last focus minutes this week. Next week will show a '
              'real comparison.',
          tone: InsightTone.neutral,
        ),
      );
      return;
    }

    final growth = ((last - previous) / previous) * 100;
    out.add(
      Insight(
        id: 'focus_trend',
        title: growth >= 0
            ? 'More deep work than last week'
            : 'Focus time dropped a little',
        message: growth >= 0
            ? 'Focused minutes moved from $previous to $last '
                  '(${growth.toStringAsFixed(0)}%).'
            : 'Focused minutes moved from $previous to $last. One 25 minute '
                  'session is enough to rebuild the habit.',
        tone: growth >= 0 ? InsightTone.positive : InsightTone.tip,
      ),
    );
  }

  static void _journal(InsightsInput input, List<Insight> out) {
    final days = input.journalDaysLastWeek;
    if (days >= 5) {
      out.add(
        Insight(
          id: 'journal_consistency',
          title: 'Your reflection habit is sticking',
          message: 'You journaled on $days of the last 7 days. Reflecting this '
              'regularly makes every other number easier to read.',
          tone: InsightTone.positive,
        ),
      );
      return;
    }
    if (days == 0) {
      out.add(
        const Insight(
          id: 'journal_empty',
          title: 'A single line is enough',
          message:
              'You have not journaled this week. One sentence about today '
              'keeps the thread going.',
          tone: InsightTone.tip,
        ),
      );
    }
  }

  static void _learning(InsightsInput input, List<Insight> out) {
    final hours = input.goalHours;
    if (hours.isEmpty) return;
    final entries = hours.entries.where((entry) => entry.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (entries.isEmpty) return;
    final top = entries.first;
    out.add(
      Insight(
        id: 'goal_hours',
        title: '${top.key.label} is your main investment',
        message:
            'You have logged ${top.value.toStringAsFixed(1)} hours of '
            '${top.key.label.toLowerCase()} against your daily goals. '
            '${entries.length > 1 ? '${entries.last.key.label} sits at '
                      '${entries.last.value.toStringAsFixed(1)} hours.' : 'Add another goal type to compare.'}',
        tone: InsightTone.neutral,
      ),
    );
  }

  static Map<DateTime, double> _window(
    Map<DateTime, double> source,
    DateTime reference,
    int days,
  ) {
    final from = AppDate.addDays(reference, -(days - 1));
    return {
      for (final entry in source.entries)
        if (!entry.key.isBefore(from) && !entry.key.isAfter(reference))
          AppDate.dateOnly(entry.key): entry.value,
    };
  }

  static void _bestWeekday(Map<DateTime, double> recent, List<Insight> out) {
    final byWeekday = <int, List<double>>{};
    for (final entry in recent.entries) {
      byWeekday.putIfAbsent(entry.key.weekday, () => []).add(entry.value);
    }
    if (byWeekday.length < 2) return;

    var bestDay = byWeekday.keys.first;
    var bestAverage = -1.0;
    for (final entry in byWeekday.entries) {
      final average = ProductivityCalculator.average(entry.value);
      if (average > bestAverage) {
        bestAverage = average;
        bestDay = entry.key;
      }
    }
    // Monday = 1 in DateTime.
    const names = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    out.add(
      Insight(
        id: 'best_weekday',
        title: '${names[bestDay - 1]} is your strongest day',
        message:
            'You average ${bestAverage.toStringAsFixed(0)}% productivity on '
            '${names[bestDay - 1]}s. Schedule your hardest work then.',
        tone: InsightTone.positive,
      ),
    );
  }

  static void _weekdayVsWeekend(
    Map<DateTime, double> recent,
    List<Insight> out,
  ) {
    final weekday = <double>[];
    final weekend = <double>[];
    for (final entry in recent.entries) {
      if (entry.key.weekday >= DateTime.saturday) {
        weekend.add(entry.value);
      } else {
        weekday.add(entry.value);
      }
    }
    if (weekday.isEmpty || weekend.isEmpty) return;

    final weekdayAverage = ProductivityCalculator.average(weekday);
    final weekendAverage = ProductivityCalculator.average(weekend);
    final diff = weekdayAverage - weekendAverage;

    if (diff.abs() < 8) {
      out.add(
        const Insight(
          id: 'balance',
          title: 'Your week is balanced',
          message:
              'Weekdays and weekends are almost equally productive. A stable '
              'routine is a real strength.',
          tone: InsightTone.positive,
        ),
      );
      return;
    }

    final strongerIsWeekday = diff > 0;
    out.add(
      Insight(
        id: 'weekday_weekend',
        title: strongerIsWeekday
            ? 'Weekdays outperform weekends'
            : 'Weekends are your power days',
        message: strongerIsWeekday
            ? 'You lose ${diff.toStringAsFixed(0)} points on weekends. A short '
                  'weekend plan would close that gap.'
            : 'You gain ${(-diff).toStringAsFixed(0)} points on weekends. Try '
                  'moving one weekday task to Saturday.',
        tone: strongerIsWeekday ? InsightTone.tip : InsightTone.positive,
      ),
    );
  }

  static void _weekTrend(
    Map<DateTime, double> all,
    DateTime reference,
    List<Insight> out,
  ) {
    final thisWeek = ProductivityCalculator.averageForWeek(all, reference);
    final lastWeek = ProductivityCalculator.averageForWeek(
      all,
      AppDate.addDays(reference, -7),
    );
    if (thisWeek == 0 && lastWeek == 0) return;

    final growth = ProductivityCalculator.growth(
      current: thisWeek,
      previous: lastWeek,
    );
    if (growth == null) {
      out.add(
        Insight(
          id: 'week_baseline',
          title: 'Baseline week logged',
          message:
              'You averaged ${thisWeek.toStringAsFixed(0)}% this week. '
              'Next week will show a real comparison.',
          tone: InsightTone.neutral,
        ),
      );
      return;
    }
    out.add(
      Insight(
        id: 'week_trend',
        title: growth >= 0 ? 'This week is improving' : 'This week is slower',
        message: growth >= 0
            ? 'Your weekly average moved from ${lastWeek.toStringAsFixed(0)}% '
                  'to ${thisWeek.toStringAsFixed(0)}% '
                  '(${growth.toStringAsFixed(0)}%).'
            : 'Your weekly average dropped from '
                  '${lastWeek.toStringAsFixed(0)}% to '
                  '${thisWeek.toStringAsFixed(0)}%. Pick one small task to '
                  'rebuild momentum.',
        tone: growth >= 0 ? InsightTone.positive : InsightTone.warning,
      ),
    );
  }

  static void _consistency(
    Map<DateTime, double> all,
    DateTime reference,
    List<Insight> out,
  ) {
    var tracked = 0;
    for (var index = 0; index < 7; index++) {
      if (all.containsKey(AppDate.addDays(reference, -index))) tracked++;
    }
    if (tracked >= 6) {
      out.add(
        const Insight(
          id: 'consistency',
          title: 'Excellent consistency',
          message: 'You logged your time on 6 or more of the last 7 days.',
          tone: InsightTone.positive,
        ),
      );
    } else if (tracked <= 2) {
      out.add(
        Insight(
          id: 'consistency',
          title: 'Logging gaps',
          message:
              'You only tracked $tracked of the last 7 days. Logging takes 20 '
              'seconds and makes every statistic trustworthy.',
          tone: InsightTone.warning,
        ),
      );
    }
  }

  static void _moodCorrelation(
    Map<MoodType, double> moodProductivity,
    List<Insight> out,
  ) {
    if (moodProductivity.length < 2) return;
    final entries = moodProductivity.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final best = entries.first;
    final worst = entries.last;
    if (best.value - worst.value < 5) return;
    out.add(
      Insight(
        id: 'mood_correlation',
        title: 'Your mood shapes your output',
        message:
            'On ${best.key.label.toLowerCase()} days you average '
            '${best.value.toStringAsFixed(0)}%, versus '
            '${worst.value.toStringAsFixed(0)}% on '
            '${worst.key.label.toLowerCase()} days.',
        tone: InsightTone.tip,
      ),
    );
  }

  static void _goals(Map<GoalType, double> completion, List<Insight> out) {
    if (completion.isEmpty) return;
    final weak = completion.entries
        .where((entry) => entry.value < 0.5)
        .map((entry) => entry.key.label)
        .toList();
    if (weak.isEmpty) {
      out.add(
        const Insight(
          id: 'goals_on_track',
          title: 'Goals are on track',
          message: 'Every daily goal is at least halfway complete this week.',
          tone: InsightTone.positive,
        ),
      );
      return;
    }
    out.add(
      Insight(
        id: 'goals_weak',
        title: '${weak.first} goal needs attention',
        message:
            'You are below half of your target for ${weak.join(', ').toLowerCase()}. '
            'Shrink the target or block time for it today.',
        tone: InsightTone.warning,
      ),
    );
  }

  static void _tasks(int lastWeek, int previousWeek, List<Insight> out) {
    if (lastWeek == 0 && previousWeek == 0) return;
    if (lastWeek > previousWeek) {
      out.add(
        Insight(
          id: 'tasks_growth',
          title: 'More tasks completed',
          message:
              'You finished $lastWeek tasks this week compared to $previousWeek '
              'last week.',
          tone: InsightTone.positive,
        ),
      );
    } else if (lastWeek < previousWeek) {
      out.add(
        Insight(
          id: 'tasks_drop',
          title: 'Task throughput dropped',
          message:
              'You finished $lastWeek tasks this week versus $previousWeek last '
              'week. Try planning tomorrow the night before.',
          tone: InsightTone.warning,
        ),
      );
    }
  }
}

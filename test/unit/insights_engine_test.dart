import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/domain/insights_engine.dart';

void main() {
  final today = DateTime(2026, 11, 26);

  test('asks for more data when fewer than three days exist', () {
    final insights = InsightsEngine.generate(
      InsightsInput(
        dailyPercentages: {
          today: 80,
          today.subtract(const Duration(days: 1)): 70,
        },
      ),
      today: today,
    );
    expect(insights, hasLength(1));
    expect(insights.first.id, 'need_data');
  });

  test('compares weekdays with weekends using real averages', () {
    // Mon 23rd - Fri 27th weekday, Sat 21st / Sun 22nd weekend.
    final percentages = {
      DateTime(2026, 11, 23): 80.0,
      DateTime(2026, 11, 24): 90.0,
      DateTime(2026, 11, 25): 70.0,
      DateTime(2026, 11, 21): 30.0,
      DateTime(2026, 11, 22): 20.0,
    };

    final insights = InsightsEngine.generate(
      InsightsInput(dailyPercentages: percentages),
      today: today,
    );

    final comparison =
        insights.firstWhere((insight) => insight.id == 'weekday_weekend');
    expect(comparison.title, 'Weekdays outperform weekends');
    expect(comparison.message, contains('points'));
  });

  test('reports the strongest weekday', () {
    final percentages = {
      DateTime(2026, 11, 16): 40.0, // Monday
      DateTime(2026, 11, 17): 95.0, // Tuesday
      DateTime(2026, 11, 18): 45.0, // Wednesday
    };

    final insights = InsightsEngine.generate(
      InsightsInput(dailyPercentages: percentages),
      today: today,
    );

    expect(
      insights.any((insight) => insight.message.contains('Tuesdays')),
      isTrue,
    );
  });

  test('flags weak goals instead of claiming everything is fine', () {
    final percentages = {
      today: 60.0,
      today.subtract(const Duration(days: 1)): 60.0,
      today.subtract(const Duration(days: 2)): 60.0,
    };
    final insights = InsightsEngine.generate(
      InsightsInput(
        dailyPercentages: percentages,
        goalCompletion: {GoalType.study: 0.2, GoalType.workout: 1},
      ),
      today: today,
    );
    final goalInsight =
        insights.firstWhere((insight) => insight.id == 'goals_weak');
    expect(goalInsight.message, contains('study'));
  });

  test('correlates mood with productivity only with enough variety', () {
    final percentages = {
      today: 80.0,
      today.subtract(const Duration(days: 1)): 80.0,
      today.subtract(const Duration(days: 2)): 20.0,
    };
    final insights = InsightsEngine.generate(
      InsightsInput(
        dailyPercentages: percentages,
        moodProductivity: {MoodType.happy: 80, MoodType.sad: 20},
      ),
      today: today,
    );
    expect(
      insights.any((insight) => insight.id == 'mood_correlation'),
      isTrue,
    );
  });
}

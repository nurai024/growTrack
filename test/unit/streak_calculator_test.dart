import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/domain/streak_calculator.dart';

void main() {
  final today = DateTime(2026, 11, 26); // a Thursday

  group('StreakCalculator', () {
    test('returns an empty result without productive days', () {
      final result = StreakCalculator.compute(const {}, today: today);
      expect(result.current, 0);
      expect(result.longest, 0);
      expect(result.totalProductiveDays, 0);
    });

    test('counts consecutive days ending today', () {
      final days = {
        today,
        today.subtract(const Duration(days: 1)),
        today.subtract(const Duration(days: 2)),
      };
      final result = StreakCalculator.compute(days, today: today);
      expect(result.current, 3);
      expect(result.longest, 3);
    });

    test('keeps the streak alive when today is not tracked yet', () {
      final days = {
        today.subtract(const Duration(days: 1)),
        today.subtract(const Duration(days: 2)),
      };
      final result = StreakCalculator.compute(days, today: today);
      expect(result.current, 2);
    });

    test('breaks the streak after a missed day', () {
      final days = {
        today,
        today.subtract(const Duration(days: 2)),
      };
      final result = StreakCalculator.compute(days, today: today);
      expect(result.current, 1);
      expect(result.longest, 1);
    });

    test('finds the longest historical run', () {
      final days = {
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 2),
        DateTime(2026, 11, 3),
        DateTime(2026, 11, 4),
        DateTime(2026, 11, 10),
        today,
      };
      final result = StreakCalculator.compute(days, today: today);
      expect(result.longest, 4);
      expect(result.totalProductiveDays, 6);
    });

    test('counts weekly and monthly streaks', () {
      final days = {
        today,
        today.subtract(const Duration(days: 7)),
        today.subtract(const Duration(days: 14)),
        today.subtract(const Duration(days: 40)),
      };
      final result = StreakCalculator.compute(days, today: today);
      expect(result.weekly, 3);
      expect(result.monthly, greaterThanOrEqualTo(2));
    });
  });
}

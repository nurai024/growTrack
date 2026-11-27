import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/domain/productivity_calculator.dart';

void main() {
  group('ProductivityCalculator.percentage', () {
    test('computes the specification formula', () {
      expect(
        ProductivityCalculator.percentage(
          usefulHours: 6,
          unproductiveHours: 2,
        ),
        closeTo(75, 0.001),
      );
    });

    test('returns 0 instead of dividing by zero', () {
      expect(
        ProductivityCalculator.percentage(
          usefulHours: 0,
          unproductiveHours: 0,
        ),
        0,
      );
    });

    test('is 100% when only useful hours are tracked', () {
      expect(
        ProductivityCalculator.percentage(
          usefulHours: 5,
          unproductiveHours: 0,
        ),
        100,
      );
    });

    test('clamps out-of-range inputs to 0..100', () {
      expect(
        ProductivityCalculator.percentage(
          usefulHours: 10,
          unproductiveHours: -5,
        ),
        100,
      );
    });
  });

  group('ProductivityCalculator statistics', () {
    test('average ignores an empty list', () {
      expect(ProductivityCalculator.average(const []), 0);
      expect(ProductivityCalculator.average([50, 100, 0]), closeTo(50, 0.001));
    });

    test('growth handles a zero previous value without infinity', () {
      expect(
        ProductivityCalculator.growth(current: 40, previous: 0),
        100,
      );
      expect(
        ProductivityCalculator.growth(current: 0, previous: 0),
        0,
      );
      expect(
        ProductivityCalculator.growth(current: 60, previous: 40),
        closeTo(50, 0.001),
      );
    });

    test('weekly average only counts tracked days in that week', () {
      final weekStart = DateTime(2026, 11, 23); // Monday
      final percentages = {
        weekStart: 50.0,
        weekStart.add(const Duration(days: 2)): 90.0,
        weekStart.add(const Duration(days: 8)): 10.0,
      };
      expect(
        ProductivityCalculator.averageForWeek(percentages, weekStart),
        closeTo(70, 0.001),
      );
    });

    test('best and worst day come from the supplied metrics', () {
      final metrics = [
        DailyMetric(date: DateTime(2026, 11, 1), value: 40),
        DailyMetric(date: DateTime(2026, 11, 2), value: 90),
        DailyMetric(date: DateTime(2026, 11, 3), value: 10),
      ];
      expect(ProductivityCalculator.bestDay(metrics)!.value, 90);
      expect(ProductivityCalculator.worstDay(metrics)!.value, 10);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/domain/level_system.dart';

void main() {
  group('ProductivityLevel boundaries', () {
    test('0 to below 30 is Lazy Mode', () {
      expect(ProductivityLevel.forPercentage(0).label, 'Lazy Mode');
      expect(ProductivityLevel.forPercentage(29.99).label, 'Lazy Mode');
    });

    test('30 to below 60 is Improving', () {
      expect(ProductivityLevel.forPercentage(30).label, 'Improving');
      expect(ProductivityLevel.forPercentage(59.99).label, 'Improving');
    });

    test('60 to below 80 is Productive', () {
      expect(ProductivityLevel.forPercentage(60).label, 'Productive');
      expect(ProductivityLevel.forPercentage(79.99).label, 'Productive');
    });

    test('80 and above is Beast Mode, including 100', () {
      expect(ProductivityLevel.forPercentage(80).label, 'Beast Mode');
      expect(ProductivityLevel.forPercentage(100).label, 'Beast Mode');
    });

    test('out of range values are clamped to an existing level', () {
      expect(ProductivityLevel.forPercentage(-20).label, 'Lazy Mode');
      expect(ProductivityLevel.forPercentage(140).label, 'Beast Mode');
      expect(ProductivityLevel.forPercentage(double.nan).label, 'Lazy Mode');
    });

    test('every 0.5 step maps to exactly one level', () {
      for (var value = 0.0; value <= 100; value += 0.5) {
        final matches = ProductivityLevel.all
            .where(
              (level) =>
                  value >= level.minInclusive && value < level.maxExclusive,
            )
            .length;
        expect(matches, 1, reason: 'percentage $value matched $matches levels');
      }
    });
  });
}

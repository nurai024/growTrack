import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/domain/level_system.dart';

void main() {
  group('ProductivityLevel boundaries', () {
    test('0 to below 30 is Gentle Start', () {
      expect(ProductivityLevel.forPercentage(0).label, 'Gentle Start');
      expect(ProductivityLevel.forPercentage(29.99).label, 'Gentle Start');
    });

    test('30 to below 60 is Building Momentum', () {
      expect(ProductivityLevel.forPercentage(30).label, 'Building Momentum');
      expect(ProductivityLevel.forPercentage(59.99).label, 'Building Momentum');
    });

    test('60 to below 80 is Strong Rhythm', () {
      expect(ProductivityLevel.forPercentage(60).label, 'Strong Rhythm');
      expect(ProductivityLevel.forPercentage(79.99).label, 'Strong Rhythm');
    });

    test('80 and above is Peak Flow, including 100', () {
      expect(ProductivityLevel.forPercentage(80).label, 'Peak Flow');
      expect(ProductivityLevel.forPercentage(100).label, 'Peak Flow');
    });

    test('out of range values are clamped to an existing level', () {
      expect(ProductivityLevel.forPercentage(-20).label, 'Gentle Start');
      expect(ProductivityLevel.forPercentage(140).label, 'Peak Flow');
      expect(ProductivityLevel.forPercentage(double.nan).label, 'Gentle Start');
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

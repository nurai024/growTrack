import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/features/productivity/application/productivity_providers.dart';

void main() {
  group('productivity input parsing', () {
    test('blank fields are missing values, not zero', () {
      expect(ProductivityFormState.parseHours(''), isNull);
      expect(ProductivityFormState.parseHours('   '), isNull);
      expect(ProductivityFormState.inputError(''), isNull);
    });

    test('accepts plain and comma decimals', () {
      expect(ProductivityFormState.parseHours('1.5'), 1.5);
      expect(ProductivityFormState.parseHours('1,5'), 1.5);
      expect(ProductivityFormState.inputError('2'), isNull);
    });

    test('reports unparseable and out-of-range values instead of saving 0', () {
      expect(ProductivityFormState.parseHours('abc'), isNull);
      expect(ProductivityFormState.inputError('abc'), 'Enter a number');
      expect(ProductivityFormState.inputError('-1'), 'Must be 0 or more');
      expect(ProductivityFormState.inputError('25'), 'Max 24 hours');
    });
  });
}

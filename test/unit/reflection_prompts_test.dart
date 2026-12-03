import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/domain/reflection_prompts.dart';

void main() {
  test('the same day always shows the same prompt', () {
    final day = DateTime(2026, 11, 26);
    expect(ReflectionPrompts.forDay(day), ReflectionPrompts.forDay(day));
  });

  test('daily prompts rotate across a week', () {
    final prompts = {
      for (var index = 0; index < 7; index++)
        ReflectionPrompts.forDay(DateTime(2026, 11, 23 + index)),
    };
    expect(prompts.length, greaterThan(1));
  });

  test('the same week always shows the same prompt', () {
    // Different days of one week must resolve to one weekly prompt.
    final first = ReflectionPrompts.forWeek(DateTime(2026, 11, 23));
    final midWeek = ReflectionPrompts.forWeek(DateTime(2026, 11, 26));
    expect(midWeek, first);
  });

  test('every prompt comes from the published list', () {
    for (var offset = 0; offset < 400; offset++) {
      final day = DateTime(2026, 1, 1).add(Duration(days: offset));
      expect(ReflectionPrompts.daily, contains(ReflectionPrompts.forDay(day)));
      expect(
        ReflectionPrompts.weekly,
        contains(ReflectionPrompts.forWeek(day)),
      );
    }
  });
}

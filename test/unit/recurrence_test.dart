import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/domain/recurrence.dart';

void main() {
  DateTime day(int month, int date) => DateTime(2026, month, date);

  group('daily', () {
    test('respects the interval and inclusive window', () {
      final rule = RecurrenceRule(kind: RecurrenceKind.daily, interval: 2);
      final dates = rule.occurrences(
        anchor: day(11, 1),
        from: day(11, 1),
        to: day(11, 7),
      );
      expect(dates, [day(11, 1), day(11, 3), day(11, 5), day(11, 7)]);
    });

    test('does not skip future occurrences when earlier ones are missed', () {
      final rule = RecurrenceRule(kind: RecurrenceKind.daily);
      final dates = rule.occurrences(
        anchor: day(11, 1),
        from: day(11, 20),
        to: day(11, 22),
      );
      expect(dates, [day(11, 20), day(11, 21), day(11, 22)]);
    });
  });

  group('weekly and custom', () {
    test('weekly uses the anchor weekday by default', () {
      // 2026-11-02 is a Monday.
      final rule = RecurrenceRule(kind: RecurrenceKind.weekly);
      final dates = rule.occurrences(
        anchor: day(11, 2),
        from: day(11, 2),
        to: day(11, 23),
      );
      expect(dates, [day(11, 2), day(11, 9), day(11, 16), day(11, 23)]);
    });

    test('custom weekdays and a two-week interval', () {
      final mask =
          RecurrenceRule.weekdayBit(DateTime.monday) |
          RecurrenceRule.weekdayBit(DateTime.wednesday) |
          RecurrenceRule.weekdayBit(DateTime.friday);
      final rule = RecurrenceRule(
        kind: RecurrenceKind.custom,
        interval: 2,
        weekdays: mask,
      );
      final dates = rule.occurrences(
        anchor: day(11, 2), // Monday
        from: day(11, 2),
        to: day(11, 20),
      );
      expect(dates, [
        day(11, 2),
        day(11, 4),
        day(11, 6),
        day(11, 16),
        day(11, 18),
        day(11, 20),
      ]);
    });

    test('weekday mask helpers round-trip', () {
      final mask = RecurrenceRule.weekdayBit(DateTime.sunday);
      expect(RecurrenceRule.includesWeekday(mask, DateTime.sunday), isTrue);
      expect(RecurrenceRule.includesWeekday(mask, DateTime.monday), isFalse);
    });
  });

  group('monthly', () {
    test('keeps the anchor day of month', () {
      final rule = RecurrenceRule(kind: RecurrenceKind.monthly);
      final dates = rule.occurrences(
        anchor: day(1, 15),
        from: day(1, 15),
        to: date(2026, 4, 30),
      );
      expect(dates, [day(1, 15), day(2, 15), day(3, 15), day(4, 15)]);
    });

    test('clamps the 31st to the end of shorter months', () {
      final rule = RecurrenceRule(kind: RecurrenceKind.monthly);
      final dates = rule.occurrences(
        anchor: DateTime(2026, 1, 31),
        from: DateTime(2026, 1, 31),
        to: DateTime(2026, 3, 31),
      );
      expect(dates, [
        DateTime(2026, 1, 31),
        DateTime(2026, 2, 28),
        DateTime(2026, 3, 31),
      ]);
    });
  });

  group('bounds and modes', () {
    test('stops at the optional end date', () {
      final rule = RecurrenceRule(
        kind: RecurrenceKind.daily,
        endDate: day(11, 5),
      );
      final dates = rule.occurrences(
        anchor: day(11, 1),
        from: day(11, 1),
        to: day(11, 30),
      );
      expect(dates.last, day(11, 5));
    });

    test('scheduled occurrences are unique even across a clamped window', () {
      final rule = RecurrenceRule(kind: RecurrenceKind.daily);
      final dates = rule.occurrences(
        anchor: day(11, 1),
        from: day(11, 1),
        to: day(11, 1),
      );
      expect(dates, [day(11, 1)]);
    });

    test('after-completion mode generates nothing ahead of time', () {
      final rule = RecurrenceRule(
        kind: RecurrenceKind.daily,
        mode: RecurrenceMode.afterCompletion,
      );
      expect(
        rule.occurrences(anchor: day(11, 1), from: day(11, 1), to: day(11, 30)),
        isEmpty,
      );
      expect(rule.nextAfter(day(11, 1), anchor: day(11, 1)), day(11, 2));
    });

    test('nextAfter respects the repeat interval', () {
      final rule = RecurrenceRule(kind: RecurrenceKind.daily, interval: 3);
      expect(rule.nextAfter(day(11, 1), anchor: day(11, 1)), day(11, 4));
    });

    test('a non-recurring rule yields no dates', () {
      expect(
        RecurrenceRule.none.occurrences(
          anchor: day(11, 1),
          from: day(11, 1),
          to: day(11, 30),
        ),
        isEmpty,
      );
    });
  });
}

DateTime date(int year, int month, int day) => DateTime(year, month, day);

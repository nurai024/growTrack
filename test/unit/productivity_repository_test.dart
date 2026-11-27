import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/errors/app_exception.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/productivity_repository.dart';

void main() {
  late AppDatabase database;
  late ProductivityRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = ProductivityRepository(database.productivityDao);
  });

  tearDown(() async => database.close());

  test('saves a day and keeps one row per date', () async {
    final day = DateTime(2026, 11, 20);
    await repository.saveDay(
      day: day,
      usefulHours: 6,
      unproductiveHours: 2,
      note: 'Good focus',
    );

    var days = await repository.watchAll().first;
    expect(days, hasLength(1));
    expect(days.single.percentage, closeTo(75, 0.001));
    expect(days.single.note, 'Good focus');

    await repository.saveDay(
      day: day,
      usefulHours: 4,
      unproductiveHours: 6,
    );

    days = await repository.watchAll().first;
    expect(days, hasLength(1));
    expect(days.single.percentage, closeTo(40, 0.001));
  });

  test('never divides by zero when nothing is tracked', () async {
    await repository.saveDay(
      day: DateTime(2026, 11, 21),
      usefulHours: 0,
      unproductiveHours: 0,
    );
    final days = await repository.watchAll().first;
    expect(days.single.percentage, 0);
    expect(days.single.isTracked, isFalse);
  });

  test('rejects negative hours', () async {
    await expectLater(
      repository.saveDay(
        day: DateTime(2026, 11, 22),
        usefulHours: -1,
        unproductiveHours: 2,
      ),
      throwsA(isA<ValidationException>()),
    );
  });

  test('rejects more than 24 tracked hours in a day', () async {
    await expectLater(
      repository.saveDay(
        day: DateTime(2026, 11, 22),
        usefulHours: 20,
        unproductiveHours: 6,
      ),
      throwsA(isA<ValidationException>()),
    );
  });

  test('deletes a single day without touching others', () async {
    await repository.saveDay(
      day: DateTime(2026, 11, 10),
      usefulHours: 3,
      unproductiveHours: 1,
    );
    await repository.saveDay(
      day: DateTime(2026, 11, 11),
      usefulHours: 5,
      unproductiveHours: 0,
    );

    await repository.deleteDay(DateTime(2026, 11, 10));

    final days = await repository.watchAll().first;
    expect(days, hasLength(1));
    expect(days.single.date, DateTime(2026, 11, 11));
  });

  test('watchPercentages creates the map used by charts', () async {
    await repository.saveDay(
      day: DateTime(2026, 11, 12),
      usefulHours: 3,
      unproductiveHours: 1,
    );
    final percentages = await repository.watchPercentages().first;
    expect(percentages[DateTime(2026, 11, 12)], closeTo(75, 0.001));
  });
}

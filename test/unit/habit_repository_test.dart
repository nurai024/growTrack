import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/core/errors/app_exception.dart';
import 'package:growtrack/core/utils/app_date.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/habit_repository.dart';

void main() {
  late AppDatabase database;
  late HabitRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = HabitRepository(database.habitDao);
  });

  tearDown(() async => database.close());

  Future<int> createHabit({
    HabitKind kind = HabitKind.checkbox,
    double target = 1,
    String unit = '',
    int weekdays = 127,
    int restWeekdays = 0,
  }) {
    return repository.createHabit(
      title: 'Read',
      kind: kind,
      targetValue: target,
      unit: unit,
      weekdays: weekdays,
      restWeekdays: restWeekdays,
      scheduleKind: HabitScheduleKind.daily,
    );
  }

  test('create validates the title, target and schedule', () async {
    expect(
      () => repository.createHabit(
        title: '   ',
        kind: HabitKind.checkbox,
        scheduleKind: HabitScheduleKind.daily,
        weekdays: 127,
      ),
      throwsA(isA<ValidationException>()),
    );
    expect(
      () => repository.createHabit(
        title: 'Run',
        kind: HabitKind.measurable,
        targetValue: 0,
        scheduleKind: HabitScheduleKind.daily,
        weekdays: 127,
      ),
      throwsA(isA<ValidationException>()),
    );
    expect(
      () => repository.createHabit(
        title: 'Run',
        kind: HabitKind.checkbox,
        scheduleKind: HabitScheduleKind.custom,
        weekdays: 1,
        restWeekdays: 2,
      ),
      throwsA(isA<ValidationException>()),
    );
  });

  test('logging a day twice replaces the value instead of stacking', () async {
    final id = await createHabit(kind: HabitKind.measurable, target: 10);
    await repository.setValue(id, AppDate.today(), 4);
    await repository.setValue(id, AppDate.today(), 7);

    final entries = await repository.watchEntries(id).first;
    expect(entries, hasLength(1));
    expect(entries.single.value, 7);

    await repository.addValue(id, AppDate.today(), 3);
    final afterAdd = await repository.watchEntries(id).first;
    expect(afterAdd.single.value, 10);

    await repository.setValue(id, AppDate.today(), 0);
    expect(await repository.watchEntries(id).first, isEmpty);
  });

  test('future days cannot be logged or marked as rest', () async {
    final id = await createHabit();
    final tomorrow = AppDate.addDays(AppDate.today(), 1);
    expect(
      () => repository.setValue(id, tomorrow, 1),
      throwsA(isA<ValidationException>()),
    );
    expect(
      () => repository.markRestDay(id, tomorrow),
      throwsA(isA<ValidationException>()),
    );
  });

  test('rest days are idempotent and can be cleared', () async {
    final id = await createHabit();
    final day = AppDate.addDays(AppDate.today(), -1);
    await repository.markRestDay(id, day);
    await repository.markRestDay(id, day);
    expect(await repository.watchSkips(id).first, hasLength(1));

    await repository.clearRestDay(id, day);
    expect(await repository.watchSkips(id).first, isEmpty);
  });

  test('checkbox toggle uses the target and never goes negative', () async {
    final id = await createHabit();
    await repository.toggleCheckbox(id, AppDate.today());
    var entries = await repository.watchEntries(id).first;
    expect(entries.single.value, 1);

    await repository.toggleCheckbox(id, AppDate.today());
    entries = await repository.watchEntries(id).first;
    expect(entries, isEmpty);
  });

  test(
    'delete hides a habit, archive separates it and restore brings it back',
    () async {
      final id = await createHabit();
      await repository.setValue(id, AppDate.today(), 1);

      await repository.setArchived(id, true);
      expect(await repository.watchLibrary().first, isEmpty);
      expect(await repository.watchArchived().first, hasLength(1));

      await repository.setArchived(id, false);
      await repository.deleteHabit(id);
      expect(await repository.watchLibrary().first, isEmpty);
      expect(await repository.watchDeleted().first, hasLength(1));

      await repository.restoreHabit(id);
      final library = await repository.watchLibrary().first;
      expect(library, hasLength(1));
      // History survived the soft delete.
      expect(library.single.entries, hasLength(1));
    },
  );

  test('update rejects a habit that no longer exists', () async {
    expect(
      () => repository.updateHabit(
        id: 999,
        title: 'Ghost',
        scheduleKind: HabitScheduleKind.daily,
        weekdays: 127,
        kind: HabitKind.checkbox,
      ),
      throwsA(isA<NotFoundException>()),
    );
  });
}

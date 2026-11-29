import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/core/errors/app_exception.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/schedule_repository.dart';

void main() {
  late AppDatabase database;
  late ScheduleRepository repository;
  final day = DateTime(2026, 11, 28);

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = ScheduleRepository(database.scheduleDao);
  });

  tearDown(() async => database.close());

  Future<int> block(int start, int end, String title) => repository.addBlock(
    day: day,
    startMinute: start,
    endMinute: end,
    title: title,
    kind: ScheduleKind.focus,
  );

  test('creates blocks ordered by start time', () async {
    await block(13 * 60, 14 * 60, 'Afternoon');
    await block(9 * 60, 10 * 60, 'Morning');

    final blocks = await repository.watchDay(day).first;
    expect(blocks.map((b) => b.title), ['Morning', 'Afternoon']);
  });

  test('rejects an overlapping block with a clear conflict message', () async {
    await block(9 * 60, 10 * 60, 'Deep work');

    await expectLater(
      block(9 * 60 + 30, 10 * 60 + 30, 'Call'),
      throwsA(
        isA<ScheduleConflictException>().having(
          (error) => error.message,
          'message',
          contains('Deep work'),
        ),
      ),
    );
  });

  test('touching boundaries are allowed', () async {
    await block(9 * 60, 10 * 60, 'First');
    await block(10 * 60, 11 * 60, 'Second');
    expect(await repository.watchDay(day).first, hasLength(2));
  });

  test('rescheduling onto another block is rejected', () async {
    final first = await block(9 * 60, 10 * 60, 'First');
    await block(11 * 60, 12 * 60, 'Second');

    await expectLater(
      repository.rescheduleBlock(first, 11 * 60 + 30),
      throwsA(isA<ScheduleConflictException>()),
    );

    // The failed move must not have changed the stored block.
    final blocks = await repository.watchDay(day).first;
    final unchanged = blocks.firstWhere((b) => b.id == first);
    expect(unchanged.startMinute, 9 * 60);
  });

  test('rejects invalid ranges', () async {
    await expectLater(
      block(10 * 60, 10 * 60, 'Zero length'),
      throwsA(isA<ValidationException>()),
    );
    await expectLater(
      block(11 * 60, 10 * 60, 'Backwards'),
      throwsA(isA<ValidationException>()),
    );
    await expectLater(
      repository.addBlock(
        day: day,
        startMinute: 9 * 60,
        endMinute: 10 * 60,
        title: '   ',
      ),
      throwsA(isA<ValidationException>()),
    );
  });

  test('finds the first free slot after existing blocks', () async {
    await block(8 * 60, 9 * 60, 'Morning routine');
    await block(9 * 60 + 30, 10 * 60, 'Standup');

    final slot = await repository.nextFreeMinute(day: day, durationMinutes: 30);
    expect(slot, 7 * 60);

    final later = await repository.nextFreeMinute(
      day: day,
      durationMinutes: 60,
      fromMinute: 9 * 60,
    );
    expect(later, 10 * 60);
  });

  test('updating a block checks the new time but ignores itself', () async {
    final id = await block(9 * 60, 10 * 60, 'Focus');

    await repository.updateBlock(
      id: id,
      day: day,
      startMinute: 9 * 60 + 15,
      endMinute: 10 * 60 + 15,
      title: 'Focus (moved)',
      kind: ScheduleKind.focus,
    );

    final updated = (await repository.watchDay(day).first).single;
    expect(updated.startMinute, 9 * 60 + 15);
    expect(updated.title, 'Focus (moved)');
  });
}

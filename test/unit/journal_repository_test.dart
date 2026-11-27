import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/errors/app_exception.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/journal_repository.dart';

void main() {
  late AppDatabase database;
  late JournalRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = JournalRepository(database.journalDao);
  });

  tearDown(() async => database.close());

  test('saves an entry for a date and reads it back', () async {
    final id = await repository.saveEntry(
      JournalDraft(
        date: DateTime(2026, 11, 18),
        bestMoment: 'Finished the prototype',
        learned: 'Start earlier',
        thoughts: 'Tired but proud',
        reflection: 'Protect mornings',
      ),
    );

    final entry = await repository.findDay(DateTime(2026, 11, 18));

    expect(entry, isNotNull);
    expect(entry!.id, id);
    expect(entry.bestMoment, 'Finished the prototype');
    expect(entry.learned, 'Start earlier');
    expect(entry.reflection, 'Protect mornings');
  });

  test('editing the same date updates instead of duplicating', () async {
    final date = DateTime(2026, 11, 19);
    await repository.saveEntry(
      JournalDraft(date: date, bestMoment: 'First version'),
    );
    await repository.saveEntry(
      JournalDraft(date: date, bestMoment: 'Updated version'),
    );

    final entries = await repository.watchAll().first;
    expect(entries, hasLength(1));
    expect(entries.single.bestMoment, 'Updated version');
  });

  test('rejects an empty entry', () {
    expect(
      () => repository.saveEntry(JournalDraft(date: DateTime(2026, 11, 20))),
      throwsA(isA<ValidationException>()),
    );
  });

  test('deletes an entry', () async {
    final id = await repository.saveEntry(
      JournalDraft(
        date: DateTime(2026, 11, 21),
        thoughts: 'Something to remember',
      ),
    );
    await repository.deleteEntry(id);
    expect(await repository.findDay(DateTime(2026, 11, 21)), isNull);
  });

  test('watchDay exposes reactive updates', () async {
    final date = DateTime(2026, 11, 22);
    expect(await repository.watchDay(date).first, isNull);

    await repository.saveEntry(
      JournalDraft(date: date, bestMoment: 'Reactive moment'),
    );
    final entry = await repository.watchDay(date).first;
    expect(entry!.bestMoment, 'Reactive moment');
  });
}

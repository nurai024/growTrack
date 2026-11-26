import 'package:drift/drift.dart';

import '../app_database.dart';

import '../tables.dart';

part 'journal_dao.g.dart';

@DriftAccessor(tables: [JournalEntries])
class JournalDao extends DatabaseAccessor<AppDatabase>
    with _$JournalDaoMixin {
  JournalDao(super.db);

  Stream<List<JournalEntry>> watchAll() => (select(journalEntries)
        ..orderBy([(e) => OrderingTerm(expression: e.date, mode: OrderingMode.desc)]))
      .watch();

  Stream<JournalEntry?> watchForDay(DateTime day) =>
      (select(journalEntries)..where((e) => e.date.equals(_day(day))))
          .watchSingleOrNull();

  Future<JournalEntry?> findByDay(DateTime day) =>
      (select(journalEntries)..where((e) => e.date.equals(_day(day))))
          .getSingleOrNull();

  Future<JournalEntry?> findById(int id) =>
      (select(journalEntries)..where((e) => e.id.equals(id)))
          .getSingleOrNull();

  Stream<JournalEntry?> watchById(int id) =>
      (select(journalEntries)..where((e) => e.id.equals(id)))
          .watchSingleOrNull();

  Future<int> upsert({
    required DateTime day,
    required String bestMoment,
    required String learned,
    required String thoughts,
    required String reflection,
  }) async {
    final date = _day(day);
    final now = DateTime.now();
    final existing = await findByDay(date);
    if (existing == null) {
      return into(journalEntries).insert(
        JournalEntriesCompanion.insert(
          date: date,
          bestMoment: Value(bestMoment),
          learned: Value(learned),
          thoughts: Value(thoughts),
          reflection: Value(reflection),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    await (update(journalEntries)..where((e) => e.id.equals(existing.id)))
        .write(
      JournalEntriesCompanion(
        bestMoment: Value(bestMoment),
        learned: Value(learned),
        thoughts: Value(thoughts),
        reflection: Value(reflection),
        updatedAt: Value(now),
      ),
    );
    return existing.id;
  }

  Future<int> deleteEntry(int id) =>
      (delete(journalEntries)..where((e) => e.id.equals(id))).go();

  Future<void> clearAll() => delete(journalEntries).go();

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

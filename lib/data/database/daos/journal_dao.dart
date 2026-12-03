import 'package:drift/drift.dart';

import '../app_database.dart';

import '../tables.dart';

part 'journal_dao.g.dart';

@DriftAccessor(tables: [JournalEntries])
class JournalDao extends DatabaseAccessor<AppDatabase> with _$JournalDaoMixin {
  JournalDao(super.db);

  Stream<List<JournalEntry>> watchAll() =>
      (select(journalEntries)..orderBy([
            (e) => OrderingTerm(expression: e.date, mode: OrderingMode.desc),
          ]))
          .watch();

  Stream<JournalEntry?> watchForDay(DateTime day) => (select(
    journalEntries,
  )..where((e) => e.date.equals(_day(day)))).watchSingleOrNull();

  Future<JournalEntry?> findByDay(DateTime day) => (select(
    journalEntries,
  )..where((e) => e.date.equals(_day(day)))).getSingleOrNull();

  Future<JournalEntry?> findById(int id) =>
      (select(journalEntries)..where((e) => e.id.equals(id))).getSingleOrNull();

  Stream<JournalEntry?> watchById(int id) => (select(
    journalEntries,
  )..where((e) => e.id.equals(id))).watchSingleOrNull();

  Future<int> upsert({
    required DateTime day,
    required String bestMoment,
    required String learned,
    required String thoughts,
    required String reflection,
    String gratitude = '',
    String dailyLearning = '',
    int energyLevel = 3,
    String guidedReflection = '',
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
          gratitude: Value(gratitude),
          dailyLearning: Value(dailyLearning),
          energyLevel: Value(energyLevel),
          guidedReflection: Value(guidedReflection),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    await (update(
      journalEntries,
    )..where((e) => e.id.equals(existing.id))).write(
      JournalEntriesCompanion(
        bestMoment: Value(bestMoment),
        learned: Value(learned),
        thoughts: Value(thoughts),
        reflection: Value(reflection),
        gratitude: Value(gratitude),
        dailyLearning: Value(dailyLearning),
        energyLevel: Value(energyLevel),
        guidedReflection: Value(guidedReflection),
        updatedAt: Value(now),
      ),
    );
    return existing.id;
  }

  /// Every entry, oldest first. Used for journal consistency statistics.
  Future<List<JournalEntry>> getAll() => (select(
    journalEntries,
  )..orderBy([(e) => OrderingTerm(expression: e.date)])).get();

  Future<int> count() async {
    final rows = journalEntries.id.count();
    final query = selectOnly(journalEntries)..addColumns([rows]);
    final row = await query.getSingle();
    return row.read(rows) ?? 0;
  }

  Future<int> deleteEntry(int id) =>
      (delete(journalEntries)..where((e) => e.id.equals(id))).go();

  Future<void> clearAll() => delete(journalEntries).go();

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

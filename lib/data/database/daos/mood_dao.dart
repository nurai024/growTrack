import 'package:drift/drift.dart';

import '../app_database.dart';

import '../../../core/constants/enums.dart';
import '../tables.dart';

part 'mood_dao.g.dart';

@DriftAccessor(tables: [MoodRecords])
class MoodDao extends DatabaseAccessor<AppDatabase> with _$MoodDaoMixin {
  MoodDao(super.db);

  Stream<List<MoodRecord>> watchAll() => (select(moodRecords)
        ..orderBy([(r) => OrderingTerm(expression: r.date)]))
      .watch();

  Stream<MoodRecord?> watchForDay(DateTime day) =>
      (select(moodRecords)..where((r) => r.date.equals(_day(day))))
          .watchSingleOrNull();

  Future<MoodRecord?> findByDay(DateTime day) =>
      (select(moodRecords)..where((r) => r.date.equals(_day(day))))
          .getSingleOrNull();

  Future<void> saveForDay({
    required DateTime day,
    required MoodType mood,
    String note = '',
  }) async {
    final date = _day(day);
    final existing = await findByDay(date);
    if (existing == null) {
      await into(moodRecords).insert(
        MoodRecordsCompanion.insert(
          date: date,
          mood: mood,
          note: Value(note),
          createdAt: DateTime.now(),
        ),
      );
    } else {
      await (update(moodRecords)..where((r) => r.id.equals(existing.id)))
          .write(MoodRecordsCompanion(mood: Value(mood), note: Value(note)));
    }
  }

  Future<int> deleteForDay(DateTime day) =>
      (delete(moodRecords)..where((r) => r.date.equals(_day(day)))).go();

  Future<void> clearAll() => delete(moodRecords).go();

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

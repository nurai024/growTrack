import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'weekly_reflection_dao.g.dart';

@DriftAccessor(tables: [WeeklyReflections])
class WeeklyReflectionDao extends DatabaseAccessor<AppDatabase>
    with _$WeeklyReflectionDaoMixin {
  WeeklyReflectionDao(super.db);

  Stream<List<WeeklyReflection>> watchAll() =>
      (select(weeklyReflections)..orderBy([
            (e) => OrderingTerm(expression: e.weekStart, mode: OrderingMode.desc),
          ]))
          .watch();

  Stream<WeeklyReflection?> watchWeek(DateTime weekStart) => (select(
    weeklyReflections,
  )..where((e) => e.weekStart.equals(_day(weekStart)))).watchSingleOrNull();

  Future<WeeklyReflection?> findByWeek(DateTime weekStart) => (select(
    weeklyReflections,
  )..where((e) => e.weekStart.equals(_day(weekStart)))).getSingleOrNull();

  Future<int> upsert({
    required DateTime weekStart,
    required String gratitude,
    required String dailyLearning,
    required int energyLevel,
    required String guidedReflection,
    required String reflection,
  }) async {
    final date = _day(weekStart);
    final now = DateTime.now();
    final existing = await findByWeek(date);
    if (existing == null) {
      return into(weeklyReflections).insert(
        WeeklyReflectionsCompanion.insert(
          weekStart: date,
          gratitude: Value(gratitude),
          dailyLearning: Value(dailyLearning),
          energyLevel: Value(energyLevel),
          guidedReflection: Value(guidedReflection),
          reflection: Value(reflection),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    await (update(weeklyReflections)..where((e) => e.id.equals(existing.id)))
        .write(
      WeeklyReflectionsCompanion(
        gratitude: Value(gratitude),
        dailyLearning: Value(dailyLearning),
        energyLevel: Value(energyLevel),
        guidedReflection: Value(guidedReflection),
        reflection: Value(reflection),
        updatedAt: Value(now),
      ),
    );
    return existing.id;
  }

  Future<int> deleteEntry(int id) =>
      (delete(weeklyReflections)..where((e) => e.id.equals(id))).go();

  Future<void> clearAll() => delete(weeklyReflections).go();

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

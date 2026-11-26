import 'package:drift/drift.dart';

import '../app_database.dart';

import '../tables.dart';

part 'productivity_dao.g.dart';

@DriftAccessor(tables: [ProductivityRecords])
class ProductivityDao extends DatabaseAccessor<AppDatabase>
    with _$ProductivityDaoMixin {
  ProductivityDao(super.db);

  /// All records, newest first. Small personal data set, and the aggregates are
  /// computed in Dart by [ProductivityCalculator].
  Stream<List<ProductivityRecord>> watchAll() => (select(productivityRecords)
        ..orderBy([(r) => OrderingTerm(expression: r.date)]))
      .watch();

  Stream<List<ProductivityRecord>> watchBetween(DateTime from, DateTime to) {
    return (select(productivityRecords)
          ..where(
            (r) =>
                r.date.isBiggerOrEqualValue(_day(from)) &
                r.date.isSmallerThanValue(_day(to)),
          )
          ..orderBy([(r) => OrderingTerm(expression: r.date)]))
        .watch();
  }

  Stream<ProductivityRecord?> watchForDay(DateTime day) {
    final start = _day(day);
    return (select(productivityRecords)
          ..where((r) => r.date.equals(start)))
        .watchSingleOrNull();
  }

  Future<ProductivityRecord?> findByDay(DateTime day) =>
      (select(productivityRecords)..where((r) => r.date.equals(_day(day))))
          .getSingleOrNull();

  /// Inserts or replaces the record for a day, enforcing one row per date.
  Future<void> saveForDay({
    required DateTime day,
    required double usefulHours,
    required double unproductiveHours,
    String note = '',
  }) async {
    final date = _day(day);
    final existing = await findByDay(date);
    if (existing == null) {
      await into(productivityRecords).insert(
        ProductivityRecordsCompanion.insert(
          date: date,
          usefulHours: usefulHours,
          unproductiveHours: unproductiveHours,
          note: Value(note),
          createdAt: DateTime.now(),
        ),
      );
    } else {
      await (update(productivityRecords)
            ..where((r) => r.id.equals(existing.id)))
          .write(
        ProductivityRecordsCompanion(
          usefulHours: Value(usefulHours),
          unproductiveHours: Value(unproductiveHours),
          note: Value(note),
        ),
      );
    }
  }

  Future<int> deleteForDay(DateTime day) =>
      (delete(productivityRecords)..where((r) => r.date.equals(_day(day))))
          .go();

  Future<void> clearAll() => delete(productivityRecords).go();

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

import 'package:drift/drift.dart';

import '../app_database.dart';

import '../tables.dart';

part 'schedule_dao.g.dart';

@DriftAccessor(tables: [ScheduleBlocks])
class ScheduleDao extends DatabaseAccessor<AppDatabase>
    with _$ScheduleDaoMixin {
  ScheduleDao(super.db);

  Stream<List<ScheduleBlock>> watchDay(DateTime day) {
    final date = _day(day);
    return (select(scheduleBlocks)
          ..where((b) => b.date.equals(date))
          ..orderBy([(b) => OrderingTerm(expression: b.startMinute)]))
        .watch();
  }

  Future<List<ScheduleBlock>> blocksOn(DateTime day) {
    final date = _day(day);
    return (select(scheduleBlocks)
          ..where((b) => b.date.equals(date))
          ..orderBy([(b) => OrderingTerm(expression: b.startMinute)]))
        .get();
  }

  /// Blocks that overlap the half-open interval `[start, end)`.
  ///
  /// Touching boundaries (one block ending exactly when the next starts) are
  /// not a conflict.
  Future<List<ScheduleBlock>> overlapping({
    required DateTime day,
    required int start,
    required int end,
    int? excludeId,
  }) {
    final date = _day(day);
    final query = select(scheduleBlocks)
      ..where(
        (b) =>
            b.date.equals(date) &
            b.startMinute.isSmallerThanValue(end) &
            b.endMinute.isBiggerThanValue(start),
      )
      ..orderBy([(b) => OrderingTerm(expression: b.startMinute)]);
    if (excludeId != null) {
      query.where((b) => b.id.equals(excludeId).not());
    }
    return query.get();
  }

  Future<ScheduleBlock?> findBlock(int id) =>
      (select(scheduleBlocks)..where((b) => b.id.equals(id))).getSingleOrNull();

  Future<int> insertBlock(ScheduleBlocksCompanion entry) =>
      into(scheduleBlocks).insert(entry);

  Future<bool> updateBlock(ScheduleBlocksCompanion entry) async {
    if (!entry.id.present) return false;
    final updated = await (update(
      scheduleBlocks,
    )..where((b) => b.id.equals(entry.id.value))).write(entry);
    return updated > 0;
  }

  Future<int> deleteBlock(int id) =>
      (delete(scheduleBlocks)..where((b) => b.id.equals(id))).go();

  /// Future blocks with a reminder, used by the notification planner.
  Future<List<ScheduleBlock>> blocksWithReminders(DateTime from) {
    return (select(scheduleBlocks)..where(
          (b) =>
              b.date.isBiggerOrEqualValue(_day(from)) &
              b.reminderMinutes.isBiggerOrEqualValue(0),
        ))
        .get();
  }

  Future<void> clearAll() => delete(scheduleBlocks).go();

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

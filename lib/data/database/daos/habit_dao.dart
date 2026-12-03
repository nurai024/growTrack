import 'package:drift/drift.dart';

import '../app_database.dart';

import '../tables.dart';

part 'habit_dao.g.dart';

/// A habit together with the day-specific rows the UI needs.
class HabitWithHistory {
  const HabitWithHistory({
    required this.habit,
    required this.entries,
    required this.skips,
  });

  final Habit habit;
  final List<HabitEntry> entries;
  final List<HabitSkip> skips;
}

/// A habit plus every entry/rest row, used to compute streaks and the heatmap.
class HabitHistory {
  const HabitHistory({
    required this.habit,
    required this.entries,
    required this.skips,
  });

  final Habit habit;
  final List<HabitEntry> entries;
  final List<HabitSkip> skips;
}

@DriftAccessor(tables: [Habits, HabitEntries, HabitSkips])
class HabitDao extends DatabaseAccessor<AppDatabase> with _$HabitDaoMixin {
  HabitDao(super.db);

  /// Active habits with their history, refreshed whenever any habit row, entry
  /// or rest day changes. Keeps the list and heatmaps live without manual
  /// invalidation from widgets.
  Stream<List<HabitHistory>> watchLibrary() async* {
    yield await loadLibrary();
    final updates = db.tableUpdates(
      TableUpdateQuery.onAllTables([habits, habitEntries, habitSkips]),
    );
    await for (final _ in updates) {
      yield await loadLibrary();
    }
  }

  Future<List<HabitHistory>> loadLibrary() async {
    final rows = await watchActiveHabits().first;
    final history = <HabitHistory>[];
    for (final habit in rows) {
      history.add(
        HabitHistory(
          habit: habit,
          entries: await (select(
            habitEntries,
          )..where((e) => e.habitId.equals(habit.id))).get(),
          skips: await (select(
            habitSkips,
          )..where((s) => s.habitId.equals(habit.id))).get(),
        ),
      );
    }
    return history;
  }

  Stream<List<Habit>> watchActiveHabits() {
    return (select(habits)
          ..where((h) => h.deletedAt.isNull() & h.archivedAt.isNull())
          ..orderBy([
            (h) => OrderingTerm(expression: h.sortOrder),
            (h) => OrderingTerm(expression: h.createdAt),
          ]))
        .watch();
  }

  Stream<List<Habit>> watchArchivedHabits() {
    return (select(habits)
          ..where((h) => h.deletedAt.isNull() & h.archivedAt.isNotNull())
          ..orderBy([
            (h) =>
                OrderingTerm(expression: h.archivedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Stream<List<Habit>> watchDeletedHabits() {
    return (select(habits)
          ..where((h) => h.deletedAt.isNotNull())
          ..orderBy([
            (h) =>
                OrderingTerm(expression: h.deletedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Stream<Habit?> watchHabit(int id) => (select(
    habits,
  )..where((h) => h.id.equals(id) & h.deletedAt.isNull())).watchSingleOrNull();

  Future<Habit?> findHabit(int id) => (select(
    habits,
  )..where((h) => h.id.equals(id) & h.deletedAt.isNull())).getSingleOrNull();

  Future<List<Habit>> activeHabits() => (select(
    habits,
  )..where((h) => h.deletedAt.isNull() & h.archivedAt.isNull())).get();

  Future<int> createHabit(HabitsCompanion entry) => into(habits).insert(entry);

  Future<bool> updateHabit(HabitsCompanion entry) async {
    if (!entry.id.present) return false;
    final updated = await (update(
      habits,
    )..where((h) => h.id.equals(entry.id.value))).write(entry);
    return updated > 0;
  }

  Future<void> softDelete(int id) async {
    final now = DateTime.now();
    await (update(habits)..where((h) => h.id.equals(id))).write(
      HabitsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  Future<void> restore(int id) async {
    await (update(habits)..where((h) => h.id.equals(id))).write(
      HabitsCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> setArchived(int id, bool archived) async {
    await (update(habits)..where((h) => h.id.equals(id))).write(
      HabitsCompanion(
        archivedAt: Value(archived ? DateTime.now() : null),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Stream<List<HabitEntry>> watchEntriesFor(int habitId) {
    return (select(habitEntries)
          ..where((e) => e.habitId.equals(habitId))
          ..orderBy([(e) => OrderingTerm(expression: e.date)]))
        .watch();
  }

  Future<List<HabitEntry>> entriesFor(
    int habitId, {
    DateTime? from,
    DateTime? to,
  }) {
    final query = select(habitEntries)..where((e) => e.habitId.equals(habitId));
    if (from != null) {
      query.where((e) => e.date.isBiggerOrEqualValue(_day(from)));
    }
    if (to != null) {
      query.where((e) => e.date.isSmallerThanValue(_day(to)));
    }
    return query.get();
  }

  Stream<List<HabitEntry>> watchEntriesBetween(DateTime from, DateTime to) {
    return (select(habitEntries)..where(
          (e) =>
              e.date.isBiggerOrEqualValue(_day(from)) &
              e.date.isSmallerThanValue(_day(to)),
        ))
        .watch();
  }

  Stream<List<HabitSkip>> watchSkipsFor(int habitId) {
    return (select(
      habitSkips,
    )..where((s) => s.habitId.equals(habitId))).watch();
  }

  Future<List<HabitSkip>> skipsFor(
    int habitId, {
    DateTime? from,
    DateTime? to,
  }) {
    final query = select(habitSkips)..where((s) => s.habitId.equals(habitId));
    if (from != null) {
      query.where((s) => s.date.isBiggerOrEqualValue(_day(from)));
    }
    if (to != null) {
      query.where((s) => s.date.isSmallerThanValue(_day(to)));
    }
    return query.get();
  }

  Future<HabitEntry?> entryOn(int habitId, DateTime day) =>
      (select(
            habitEntries,
          )..where((e) => e.habitId.equals(habitId) & e.date.equals(_day(day))))
          .getSingleOrNull();

  /// One row per habit/day. Logging again replaces the value instead of
  /// stacking, so a double tap cannot inflate a measurable habit.
  Future<void> setEntry({
    required int habitId,
    required DateTime day,
    required double value,
    String note = '',
  }) async {
    final date = _day(day);
    final existing = await entryOn(habitId, date);
    final now = DateTime.now();
    if (value <= 0) {
      if (existing != null) {
        await (delete(
          habitEntries,
        )..where((e) => e.id.equals(existing.id))).go();
      }
      return;
    }
    if (existing == null) {
      await into(habitEntries).insert(
        HabitEntriesCompanion.insert(
          habitId: habitId,
          date: date,
          value: value,
          note: Value(note),
          createdAt: now,
          updatedAt: now,
        ),
      );
    } else {
      await (update(
        habitEntries,
      )..where((e) => e.id.equals(existing.id))).write(
        HabitEntriesCompanion(
          value: Value(value),
          note: Value(note),
          updatedAt: Value(now),
        ),
      );
    }
  }

  Future<void> addEntryValue({
    required int habitId,
    required DateTime day,
    required double delta,
  }) async {
    final existing = await entryOn(habitId, day);
    final next = (existing?.value ?? 0) + delta;
    await setEntry(habitId: habitId, day: day, value: next < 0 ? 0 : next);
  }

  Future<void> setRestDay({
    required int habitId,
    required DateTime day,
    String reason = '',
  }) async {
    final date = _day(day);
    final existing =
        await (select(habitSkips)
              ..where((s) => s.habitId.equals(habitId) & s.date.equals(date)))
            .getSingleOrNull();
    if (existing != null) return;
    await into(habitSkips).insert(
      HabitSkipsCompanion.insert(
        habitId: habitId,
        date: date,
        reason: Value(reason),
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> clearRestDay(int habitId, DateTime day) async {
    await (delete(
      habitSkips,
    )..where((s) => s.habitId.equals(habitId) & s.date.equals(_day(day)))).go();
  }

  /// Completed entries for a habit since a moment, used by tracked goals.
  /// Completion is evaluated in Dart because the target lives on the habit row.
  Future<int> completedCountSince(int habitId, DateTime since) async {
    final habit = await findHabit(habitId);
    if (habit == null) return 0;
    final rows =
        await (select(habitEntries)..where(
              (e) =>
                  e.habitId.equals(habitId) &
                  e.date.isBiggerOrEqualValue(_day(since)),
            ))
            .get();
    return rows
        .where(
          (entry) =>
              entry.value >= (habit.targetValue <= 0 ? 1 : habit.targetValue),
        )
        .length;
  }

  /// All-time completed habit days. A measurable entry only counts when it
  /// reaches its habit's target, matching how streaks are computed.
  Future<int> completedEntryCount() async {
    final habitRows = await (select(habits)..where(
          (h) => h.deletedAt.isNull(),
        ))
        .get();
    if (habitRows.isEmpty) return 0;
    final targets = {
      for (final habit in habitRows) habit.id: habit.targetValue <= 0
          ? 1.0
          : habit.targetValue,
    };
    final entries =
        await (select(habitEntries)..where(
              (e) => e.habitId.isIn(targets.keys),
            ))
            .get();
    return entries.where((entry) {
      final target = targets[entry.habitId];
      return target != null && entry.value >= target;
    }).length;
  }

  Future<List<Habit>> reminderHabits() {
    return (select(habits)..where(
          (h) =>
              h.deletedAt.isNull() &
              h.archivedAt.isNull() &
              h.reminderEnabled.equals(true),
        ))
        .get();
  }

  Future<void> clearAll() async {
    await delete(habitSkips).go();
    await delete(habitEntries).go();
    await delete(habits).go();
  }

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

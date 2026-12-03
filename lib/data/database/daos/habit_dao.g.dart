// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'habit_dao.dart';

// ignore_for_file: type=lint
mixin _$HabitDaoMixin on DatabaseAccessor<AppDatabase> {
  $HabitsTable get habits => attachedDatabase.habits;
  $HabitEntriesTable get habitEntries => attachedDatabase.habitEntries;
  $HabitSkipsTable get habitSkips => attachedDatabase.habitSkips;
  HabitDaoManager get managers => HabitDaoManager(this);
}

class HabitDaoManager {
  final _$HabitDaoMixin _db;
  HabitDaoManager(this._db);
  $$HabitsTableTableManager get habits =>
      $$HabitsTableTableManager(_db.attachedDatabase, _db.habits);
  $$HabitEntriesTableTableManager get habitEntries =>
      $$HabitEntriesTableTableManager(_db.attachedDatabase, _db.habitEntries);
  $$HabitSkipsTableTableManager get habitSkips =>
      $$HabitSkipsTableTableManager(_db.attachedDatabase, _db.habitSkips);
}

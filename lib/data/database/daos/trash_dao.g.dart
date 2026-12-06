// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'trash_dao.dart';

// ignore_for_file: type=lint
mixin _$TrashDaoMixin on DatabaseAccessor<AppDatabase> {
  $TasksTable get tasks => attachedDatabase.tasks;
  $HabitsTable get habits => attachedDatabase.habits;
  $JournalEntriesTable get journalEntries => attachedDatabase.journalEntries;
  $LongTermGoalsTable get longTermGoals => attachedDatabase.longTermGoals;
  $MilestonesTable get milestones => attachedDatabase.milestones;
  TrashDaoManager get managers => TrashDaoManager(this);
}

class TrashDaoManager {
  final _$TrashDaoMixin _db;
  TrashDaoManager(this._db);
  $$TasksTableTableManager get tasks =>
      $$TasksTableTableManager(_db.attachedDatabase, _db.tasks);
  $$HabitsTableTableManager get habits =>
      $$HabitsTableTableManager(_db.attachedDatabase, _db.habits);
  $$JournalEntriesTableTableManager get journalEntries =>
      $$JournalEntriesTableTableManager(
        _db.attachedDatabase,
        _db.journalEntries,
      );
  $$LongTermGoalsTableTableManager get longTermGoals =>
      $$LongTermGoalsTableTableManager(_db.attachedDatabase, _db.longTermGoals);
  $$MilestonesTableTableManager get milestones =>
      $$MilestonesTableTableManager(_db.attachedDatabase, _db.milestones);
}

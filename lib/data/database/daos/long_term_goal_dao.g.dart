// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'long_term_goal_dao.dart';

// ignore_for_file: type=lint
mixin _$LongTermGoalDaoMixin on DatabaseAccessor<AppDatabase> {
  $HabitsTable get habits => attachedDatabase.habits;
  $LongTermGoalsTable get longTermGoals => attachedDatabase.longTermGoals;
  $MilestonesTable get milestones => attachedDatabase.milestones;
  $TasksTable get tasks => attachedDatabase.tasks;
  $HabitEntriesTable get habitEntries => attachedDatabase.habitEntries;
  $FocusSessionsTable get focusSessions => attachedDatabase.focusSessions;
  LongTermGoalDaoManager get managers => LongTermGoalDaoManager(this);
}

class LongTermGoalDaoManager {
  final _$LongTermGoalDaoMixin _db;
  LongTermGoalDaoManager(this._db);
  $$HabitsTableTableManager get habits =>
      $$HabitsTableTableManager(_db.attachedDatabase, _db.habits);
  $$LongTermGoalsTableTableManager get longTermGoals =>
      $$LongTermGoalsTableTableManager(_db.attachedDatabase, _db.longTermGoals);
  $$MilestonesTableTableManager get milestones =>
      $$MilestonesTableTableManager(_db.attachedDatabase, _db.milestones);
  $$TasksTableTableManager get tasks =>
      $$TasksTableTableManager(_db.attachedDatabase, _db.tasks);
  $$HabitEntriesTableTableManager get habitEntries =>
      $$HabitEntriesTableTableManager(_db.attachedDatabase, _db.habitEntries);
  $$FocusSessionsTableTableManager get focusSessions =>
      $$FocusSessionsTableTableManager(_db.attachedDatabase, _db.focusSessions);
}

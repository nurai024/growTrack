// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'goal_dao.dart';

// ignore_for_file: type=lint
mixin _$GoalDaoMixin on DatabaseAccessor<AppDatabase> {
  $DailyGoalsTable get dailyGoals => attachedDatabase.dailyGoals;
  $GoalProgressTable get goalProgress => attachedDatabase.goalProgress;
  GoalDaoManager get managers => GoalDaoManager(this);
}

class GoalDaoManager {
  final _$GoalDaoMixin _db;
  GoalDaoManager(this._db);
  $$DailyGoalsTableTableManager get dailyGoals =>
      $$DailyGoalsTableTableManager(_db.attachedDatabase, _db.dailyGoals);
  $$GoalProgressTableTableManager get goalProgress =>
      $$GoalProgressTableTableManager(_db.attachedDatabase, _db.goalProgress);
}

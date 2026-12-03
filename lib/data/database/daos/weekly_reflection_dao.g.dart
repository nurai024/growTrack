// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'weekly_reflection_dao.dart';

// ignore_for_file: type=lint
mixin _$WeeklyReflectionDaoMixin on DatabaseAccessor<AppDatabase> {
  $WeeklyReflectionsTable get weeklyReflections =>
      attachedDatabase.weeklyReflections;
  WeeklyReflectionDaoManager get managers => WeeklyReflectionDaoManager(this);
}

class WeeklyReflectionDaoManager {
  final _$WeeklyReflectionDaoMixin _db;
  WeeklyReflectionDaoManager(this._db);
  $$WeeklyReflectionsTableTableManager get weeklyReflections =>
      $$WeeklyReflectionsTableTableManager(
        _db.attachedDatabase,
        _db.weeklyReflections,
      );
}

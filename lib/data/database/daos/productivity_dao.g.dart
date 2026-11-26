// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'productivity_dao.dart';

// ignore_for_file: type=lint
mixin _$ProductivityDaoMixin on DatabaseAccessor<AppDatabase> {
  $ProductivityRecordsTable get productivityRecords =>
      attachedDatabase.productivityRecords;
  ProductivityDaoManager get managers => ProductivityDaoManager(this);
}

class ProductivityDaoManager {
  final _$ProductivityDaoMixin _db;
  ProductivityDaoManager(this._db);
  $$ProductivityRecordsTableTableManager get productivityRecords =>
      $$ProductivityRecordsTableTableManager(
        _db.attachedDatabase,
        _db.productivityRecords,
      );
}

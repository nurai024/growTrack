import '../../domain/trash.dart';
import '../database/daos/trash_dao.dart';

/// Recently Deleted, shared by the trash screen and the startup retention
/// sweep.
class TrashRepository {
  TrashRepository(this._dao);

  final TrashDao _dao;

  Stream<List<TrashEntry>> watch() => _dao.watchTrash();

  Future<List<TrashEntry>> load() => _dao.loadTrash();

  Stream<int> watchCount() => watch().map((entries) => entries.length);

  Future<int> count() => _dao.deletedCount();

  /// Permanently removes entries past the retention window. Called on app
  /// start and whenever Recently Deleted is opened, so cleanup happens even
  /// if the user never visits the screen.
  Future<int> cleanupExpired({DateTime? now}) => _dao.purgeExpired(
    (now ?? DateTime.now()).subtract(TrashRetention.window),
  );

  Future<void> restore(TrashEntry entry) =>
      _dao.restore(entry.category, entry.id);

  Future<void> deletePermanently(TrashEntry entry) =>
      _dao.purge(entry.category, entry.id);
}

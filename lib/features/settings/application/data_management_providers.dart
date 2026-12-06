import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/backup/backup_manager.dart';
import '../../../data/providers/di_providers.dart';
import '../../../domain/trash.dart';

/// Recently Deleted, refreshed reactively after restore or purge. The retention
/// sweep runs before the first read so expired entries disappear even if the
/// user has not opened the screen for months.
final trashProvider = StreamProvider.autoDispose<List<TrashEntry>>((ref) async* {
  final repository = ref.watch(trashRepositoryProvider);
  await repository.cleanupExpired();
  yield* repository.watch();
});

final trashCountProvider = Provider.autoDispose<AsyncValue<int>>((ref) {
  return ref.watch(trashProvider).whenData((entries) => entries.length);
});

final dataInventoryProvider = FutureProvider.autoDispose<DataInventory>((ref) {
  return ref.watch(backupManagerProvider).inventory();
});

final localBackupsProvider =
    FutureProvider.autoDispose<List<BackupFileInfo>>((ref) {
      return ref.watch(backupManagerProvider).listBackups();
    });

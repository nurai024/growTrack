import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';
import '../repositories/trash_repository.dart';
import 'backup_document.dart';
import 'backup_importer.dart';

/// A backup file on the device.
class BackupFileInfo {
  const BackupFileInfo({
    required this.path,
    required this.name,
    required this.createdAt,
    required this.sizeBytes,
    required this.isSafety,
  });

  final String path;
  final String name;
  final DateTime createdAt;
  final int sizeBytes;
  final bool isSafety;
}

/// What a data-management screen shows without loading full backups.
class DataInventory {
  const DataInventory({
    required this.tasks,
    required this.subtasks,
    required this.journalEntries,
    required this.habits,
    required this.longTermGoals,
    required this.milestones,
    required this.focusSessions,
    required this.trashCount,
  });

  final int tasks;
  final int subtasks;
  final int journalEntries;
  final int habits;
  final int longTermGoals;
  final int milestones;
  final int focusSessions;
  final int trashCount;

  int get total => tasks +
      subtasks +
      journalEntries +
      habits +
      longTermGoals +
      milestones +
      focusSessions;
}

/// Creates, lists and restores JSON backups.
///
/// Files live in the app's documents directory, which works offline and needs
/// no server. The feature layer can additionally hand the JSON to the system
/// file picker so the user can keep a copy outside the app.
class BackupManager {
  BackupManager(
    this._database,
    this._trash, {
    Directory? directory,
  }) : _directoryOverride = directory;

  static const int maxKeptBackups = 10;

  final AppDatabase _database;
  final TrashRepository _trash;
  final Directory? _directoryOverride;

  /// Replace always creates a safety copy first. The returned summary carries
  /// its path so the UI can tell the user where the old data went.
  Future<ImportSummary> restore(
    BackupDocument document, {
    required ImportMode mode,
  }) async {
    String? safetyPath;
    if (mode == ImportMode.replace) {
      safetyPath = (await createBackup(safety: true)).path;
    }
    final summary = await BackupImporter(_database).apply(
      document,
      mode: mode,
    );
    return summary.withSafetyBackup(safetyPath);
  }

  Future<BackupFileInfo> createBackup({bool safety = false}) async {
    final document = await BackupDocument.capture(_database);
    final json = document.encode();
    final directory = await _backupDirectory();
    final now = DateTime.now();
    final name =
        '${safety ? 'safety' : 'growtrack'}-${_stamp(now)}.json';
    final file = File('${directory.path}/$name');
    await file.writeAsString(json, flush: true);
    await _prune(directory);
    return BackupFileInfo(
      path: file.path,
      name: name,
      createdAt: now,
      sizeBytes: utf8.encode(json).length,
      isSafety: safety,
    );
  }

  Future<List<BackupFileInfo>> listBackups() async {
    final directory = await _backupDirectory();
    final files = await directory
        .list()
        .where((entity) => entity is File && entity.path.endsWith('.json'))
        .cast<File>()
        .toList();
    final infos = <BackupFileInfo>[];
    for (final file in files) {
      final stat = await file.stat();
      final name = file.uri.pathSegments.last;
      infos.add(
        BackupFileInfo(
          path: file.path,
          name: name,
          createdAt: stat.modified,
          sizeBytes: stat.size,
          isSafety: name.startsWith('safety-'),
        ),
      );
    }
    infos.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return infos;
  }

  Future<BackupDocument> read(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw const BackupValidationException(
        'That backup file no longer exists.',
      );
    }
    return BackupDocument.decode(await file.readAsString());
  }

  Future<DataInventory> inventory() async {
    Future<int> count(String table) async {
      final row = await _database
          .customSelect('SELECT COUNT(*) AS count FROM $table')
          .getSingle();
      return row.read<int>('count');
    }

    final tasks = await _database
        .customSelect(
          'SELECT COUNT(*) AS count FROM tasks WHERE parent_task_id IS NULL',
        )
        .getSingle();
    final subtasks = await _database
        .customSelect(
          'SELECT COUNT(*) AS count FROM tasks WHERE parent_task_id IS NOT NULL',
        )
        .getSingle();
    return DataInventory(
      tasks: tasks.read<int>('count'),
      subtasks: subtasks.read<int>('count'),
      journalEntries: await count('journal_entries'),
      habits: await count('habits'),
      longTermGoals: await count('long_term_goals'),
      milestones: await count('milestones'),
      focusSessions: await count('focus_sessions'),
      trashCount: await _trash.count(),
    );
  }

  Future<Directory> _backupDirectory() async {
    final directory =
        _directoryOverride ??
        Directory(
          '${(await getApplicationDocumentsDirectory()).path}/growtrack/backups',
        );
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<void> _prune(Directory directory) async {
    final files = await directory
        .list()
        .where((entity) => entity is File && entity.path.endsWith('.json'))
        .cast<File>()
        .toList();
    if (files.length <= maxKeptBackups) return;
    final stamped = <(DateTime, File)>[];
    for (final file in files) {
      stamped.add(((await file.stat()).modified, file));
    }
    stamped.sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, file) in stamped.skip(maxKeptBackups)) {
      await file.delete();
    }
  }

  static String _stamp(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${value.year}${two(value.month)}${two(value.day)}'
        '-${two(value.hour)}${two(value.minute)}${two(value.second)}';
  }
}

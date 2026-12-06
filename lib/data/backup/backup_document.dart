import 'dart:convert';

import '../database/app_database.dart';

/// Thrown when a file is not a GrowTrack backup, is too new for this app, or
/// contains rows that cannot be decoded. The import never partially applies a
/// rejected document because validation and insertion share one transaction.
class BackupValidationException implements Exception {
  const BackupValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The on-disk JSON format.
///
/// The format is deliberately plain: a header for version checks plus one array
/// of Drift data-class objects per table. Drift's generated `toJson`/`fromJson`
/// keep dates, enums and nulls round-trippable without hand-written mappings.
class BackupDocument {
  const BackupDocument({
    required this.schemaVersion,
    required this.appVersion,
    required this.exportedAt,
    required this.data,
  });

  static const String formatId = 'growtrack-backup';
  static const int formatVersion = 1;

  /// Guards against importing a backup written by a newer app whose rows this
  /// build cannot understand.
  static const int maxRows = 200000;

  static const List<String> tableNames = [
    'tasks',
    'productivity_records',
    'mood_records',
    'journal_entries',
    'daily_goals',
    'goal_progress',
    'achievements',
    'user_settings',
    'schedule_blocks',
    'focus_sessions',
    'habits',
    'habit_entries',
    'habit_skips',
    'long_term_goals',
    'milestones',
    'weekly_reflections',
  ];

  final int schemaVersion;
  final String appVersion;
  final DateTime exportedAt;
  final Map<String, List<Map<String, dynamic>>> data;

  int get rowCount =>
      data.values.fold(0, (sum, rows) => sum + rows.length);

  Map<String, int> get tableCounts => {
    for (final entry in data.entries) entry.key: entry.value.length,
  };

  Map<String, dynamic> toJson() => {
    'format': formatId,
    'formatVersion': formatVersion,
    'schemaVersion': schemaVersion,
    'appVersion': appVersion,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'data': data,
  };

  String encode({bool pretty = true}) => pretty
      ? const JsonEncoder.withIndent('  ').convert(toJson())
      : jsonEncode(toJson());

  /// Reads all rows from the live database. Used for both user backups and the
  /// automatic safety copy taken before a replace import.
  static Future<BackupDocument> capture(
    AppDatabase database, {
    String appVersion = '1.0.0',
  }) async {
    Future<List<Map<String, dynamic>>> rows<T>(
      Future<List<T>> Function() load,
      Map<String, dynamic> Function(T) toJson,
    ) async => [for (final row in await load()) toJson(row)];

    final data = <String, List<Map<String, dynamic>>>{
      'tasks': await rows(
        () => database.select(database.tasks).get(),
        (row) => row.toJson(),
      ),
      'productivity_records': await rows(
        () => database.select(database.productivityRecords).get(),
        (row) => row.toJson(),
      ),
      'mood_records': await rows(
        () => database.select(database.moodRecords).get(),
        (row) => row.toJson(),
      ),
      'journal_entries': await rows(
        () => database.select(database.journalEntries).get(),
        (row) => row.toJson(),
      ),
      'daily_goals': await rows(
        () => database.select(database.dailyGoals).get(),
        (row) => row.toJson(),
      ),
      'goal_progress': await rows(
        () => database.select(database.goalProgress).get(),
        (row) => row.toJson(),
      ),
      'achievements': await rows(
        () => database.select(database.achievements).get(),
        (row) => row.toJson(),
      ),
      'user_settings': await rows(
        () => database.select(database.userSettings).get(),
        (row) => row.toJson(),
      ),
      'schedule_blocks': await rows(
        () => database.select(database.scheduleBlocks).get(),
        (row) => row.toJson(),
      ),
      'focus_sessions': await rows(
        () => database.select(database.focusSessions).get(),
        (row) => row.toJson(),
      ),
      'habits': await rows(
        () => database.select(database.habits).get(),
        (row) => row.toJson(),
      ),
      'habit_entries': await rows(
        () => database.select(database.habitEntries).get(),
        (row) => row.toJson(),
      ),
      'habit_skips': await rows(
        () => database.select(database.habitSkips).get(),
        (row) => row.toJson(),
      ),
      'long_term_goals': await rows(
        () => database.select(database.longTermGoals).get(),
        (row) => row.toJson(),
      ),
      'milestones': await rows(
        () => database.select(database.milestones).get(),
        (row) => row.toJson(),
      ),
      'weekly_reflections': await rows(
        () => database.select(database.weeklyReflections).get(),
        (row) => row.toJson(),
      ),
    };

    return BackupDocument(
      schemaVersion: database.schemaVersion,
      appVersion: appVersion,
      exportedAt: DateTime.now(),
      data: data,
    );
  }

  /// Parses and validates a backup file before any database write.
  factory BackupDocument.decode(String source) {
    final Object? parsed;
    try {
      parsed = jsonDecode(source);
    } on FormatException {
      throw const BackupValidationException(
        'This file is not valid JSON. Choose a GrowTrack backup.',
      );
    }
    if (parsed is! Map<String, dynamic>) {
      throw const BackupValidationException(
        'This file does not contain a GrowTrack backup object.',
      );
    }
    return BackupDocument.fromJson(parsed);
  }

  factory BackupDocument.fromJson(Map<String, dynamic> json) {
    if (json['format'] != formatId) {
      throw const BackupValidationException(
        'This is not a GrowTrack backup file.',
      );
    }
    final version = json['formatVersion'];
    if (version is! int || version < 1) {
      throw const BackupValidationException(
        'The backup format version is missing or invalid.',
      );
    }
    if (version > formatVersion) {
      throw BackupValidationException(
        'This backup was made by a newer GrowTrack version '
        '(format $version). Update the app before restoring it.',
      );
    }
    final schemaVersion = json['schemaVersion'];
    if (schemaVersion is! int || schemaVersion < 1) {
      throw const BackupValidationException(
        'The backup does not record a valid database schema version.',
      );
    }
    if (schemaVersion > AppDatabase.currentSchemaVersion) {
      throw BackupValidationException(
        'This backup needs a newer database schema (v$schemaVersion). '
        'Update GrowTrack before restoring it.',
      );
    }
    final appVersion = json['appVersion'];
    if (appVersion is! String || appVersion.trim().isEmpty) {
      throw const BackupValidationException(
        'The backup does not record the app version that created it.',
      );
    }
    final exportedAt = DateTime.tryParse(
      json['exportedAt'] is String ? json['exportedAt'] as String : '',
    );
    if (exportedAt == null) {
      throw const BackupValidationException(
        'The backup creation date is missing or invalid.',
      );
    }

    final rawData = json['data'];
    if (rawData is! Map<String, dynamic>) {
      throw const BackupValidationException(
        'The backup has no data section.',
      );
    }
    final unknown = rawData.keys.where((key) => !tableNames.contains(key));
    if (unknown.isNotEmpty) {
      throw BackupValidationException(
        'The backup contains unknown tables (${unknown.join(', ')}). '
        'It was probably made by a newer version.',
      );
    }
    final missing = tableNames.where((table) => !rawData.containsKey(table));
    if (missing.isNotEmpty) {
      throw BackupValidationException(
        'The backup is incomplete: missing ${missing.join(', ')}.',
      );
    }

    final data = <String, List<Map<String, dynamic>>>{};
    var total = 0;
    for (final table in tableNames) {
      final rows = rawData[table];
      if (rows is! List) {
        throw BackupValidationException(
          'The "$table" section is not a list of records.',
        );
      }
      final parsedRows = <Map<String, dynamic>>[];
      for (final row in rows) {
        if (row is! Map<String, dynamic>) {
          throw BackupValidationException(
            'The "$table" section contains a record that is not an object.',
          );
        }
        parsedRows.add(row);
      }
      total += parsedRows.length;
      if (total > maxRows) {
        throw BackupValidationException(
          'This backup has more than $maxRows records and cannot be restored '
          'safely.',
        );
      }
      data[table] = parsedRows;
    }

    return BackupDocument(
      schemaVersion: schemaVersion,
      appVersion: appVersion.trim(),
      exportedAt: exportedAt,
      data: data,
    );
  }
}

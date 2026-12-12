import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/data/backup/backup_document.dart';
import 'package:growtrack/data/backup/backup_importer.dart';
import 'package:growtrack/data/backup/backup_manager.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/habit_repository.dart';
import 'package:growtrack/data/repositories/journal_repository.dart';
import 'package:growtrack/data/repositories/long_term_goal_repository.dart';
import 'package:growtrack/data/repositories/task_repository.dart';
import 'package:growtrack/data/repositories/trash_repository.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('growtrack_backup_test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  AppDatabase freshDatabase() {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    return database;
  }

  Future<int> seedHabit(AppDatabase database, String title) {
    return HabitRepository(database.habitDao).createHabit(
      title: title,
      scheduleKind: HabitScheduleKind.daily,
      weekdays: 127,
      kind: HabitKind.checkbox,
    );
  }

  Future<int> seedTask(AppDatabase database, String title) {
    return TaskRepository(database.taskDao).createTask(
      title: title,
      category: TaskCategory.work,
      priority: TaskPriority.medium,
    );
  }

  test('capture and decode round-trips every table', () async {
    final database = freshDatabase();
    await seedHabit(database, 'Read 20 pages');
    await seedTask(database, 'Finish the report');
    await JournalRepository(database.journalDao).saveEntry(
      JournalDraft(date: DateTime(2026, 12, 5), bestMoment: 'A calm walk'),
    );

    final document = await BackupDocument.capture(database);
    final decoded = BackupDocument.decode(document.encode());

    expect(decoded.schemaVersion, AppDatabase.currentSchemaVersion);
    expect(decoded.appVersion, '1.0.0');
    expect(
      decoded.tableCounts.keys,
      containsAll(BackupDocument.tableNames),
    );
    expect(decoded.tableCounts['habits'], 1);
    expect(decoded.tableCounts['tasks'], 1);
    expect(decoded.tableCounts['journal_entries'], 1);
    expect(decoded.rowCount, document.rowCount);
  });

  test('rejects files that are not valid GrowTrack backups', () async {
    final database = freshDatabase();
    final document = await BackupDocument.capture(database);
    final valid = jsonDecode(document.encode()) as Map<String, dynamic>;

    expect(
      () => BackupDocument.decode('not json'),
      throwsA(isA<BackupValidationException>()),
    );
    expect(
      () => BackupDocument.decode('[]'),
      throwsA(isA<BackupValidationException>()),
    );

    Map<String, dynamic> copy() =>
        jsonDecode(jsonEncode(valid)) as Map<String, dynamic>;

    expect(
      () => BackupDocument.decode(jsonEncode(copy()..['format'] = 'other')),
      throwsA(isA<BackupValidationException>()),
    );
    expect(
      () =>
          BackupDocument.decode(jsonEncode(copy()..['formatVersion'] = 99)),
      throwsA(isA<BackupValidationException>()),
    );
    expect(
      () => BackupDocument.decode(
        jsonEncode(copy()..['schemaVersion'] = AppDatabase.currentSchemaVersion + 1),
      ),
      throwsA(isA<BackupValidationException>()),
    );
    expect(
      () => BackupDocument.decode(jsonEncode(copy()..['exportedAt'] = 'soon')),
      throwsA(isA<BackupValidationException>()),
    );

    final missingTable = copy();
    (missingTable['data'] as Map<String, dynamic>).remove('habits');
    expect(
      () => BackupDocument.decode(jsonEncode(missingTable)),
      throwsA(isA<BackupValidationException>()),
    );

    final unknownTable = copy();
    (unknownTable['data'] as Map<String, dynamic>)['secrets'] = [];
    expect(
      () => BackupDocument.decode(jsonEncode(unknownTable)),
      throwsA(isA<BackupValidationException>()),
    );
  });

  test('merge keeps local data and remaps imported relationships', () async {
    final source = freshDatabase();
    final habitId = await seedHabit(source, 'Read');
    final goals = LongTermGoalRepository(source.longTermGoalDao);
    final goalId = await goals.createGoal(
      title: 'Read 12 books',
      category: GoalCategory.personal,
      targetValue: 12,
      progressSource: GoalProgressSource.manual,
      linkedHabitId: habitId,
    );
    await goals.addMilestone(goalId: goalId, title: 'First book');
    await seedTask(source, 'Imported task');
    await JournalRepository(source.journalDao).saveEntry(
      JournalDraft(date: DateTime(2026, 12, 1), bestMoment: 'Imported journal'),
    );
    final document = await BackupDocument.capture(source);

    final target = freshDatabase();
    await seedHabit(target, 'Local habit');
    await seedTask(target, 'Local task');
    await target.settingsDao.setUsername('Local User');

    final manager = BackupManager(
      target,
      TrashRepository(target.trashDao),
      directory: tempDir,
    );
    final summary = await manager.restore(document, mode: ImportMode.merge);

    expect(summary.safetyBackupPath, isNull);
    expect(summary.inserted, greaterThan(0));

    final habits = await target.select(target.habits).get();
    expect(habits.map((habit) => habit.title), containsAll(['Local habit', 'Read']));
    final importedHabit = habits.firstWhere((habit) => habit.title == 'Read');
    final importedGoal = (await target.select(target.longTermGoals).get()).single;
    expect(importedGoal.title, 'Read 12 books');
    expect(importedGoal.linkedHabitId, importedHabit.id);
    final milestone = (await target.select(target.milestones).get()).single;
    expect(milestone.goalId, importedGoal.id);
    expect((await target.select(target.tasks).get()).length, 2);
    expect(
      (await target.select(target.journalEntries).get()).single.bestMoment,
      'Imported journal',
    );
    // Settings are deliberately local during a merge.
    expect((await target.settingsDao.getSettings())!.username, 'Local User');
  });

  test('replace restores the exact snapshot and writes a safety backup', () async {
    final source = freshDatabase();
    final habitId = await seedHabit(source, 'Read');
    final habitRepo = HabitRepository(source.habitDao);
    await habitRepo.setValue(habitId, DateTime(2026, 12, 1), 1);
    await habitRepo.markRestDay(
      habitId,
      DateTime(2026, 12, 2),
      reason: 'Recovery',
    );
    await seedTask(source, 'Only source task');
    await JournalRepository(source.journalDao).saveEntry(
      JournalDraft(date: DateTime(2026, 12, 1), bestMoment: 'Source journal'),
    );
    final document = await BackupDocument.capture(source);

    final target = freshDatabase();
    await seedHabit(target, 'Local habit');
    await seedTask(target, 'Local task');
    final manager = BackupManager(
      target,
      TrashRepository(target.trashDao),
      directory: tempDir,
    );

    final summary = await manager.restore(document, mode: ImportMode.replace);

    expect(summary.safetyBackupPath, isNotNull);
    expect(File(summary.safetyBackupPath!).existsSync(), isTrue);
    final backups = await manager.listBackups();
    expect(backups.single.isSafety, isTrue);
    expect(backups.single.path, summary.safetyBackupPath);

    final tasks = await target.select(target.tasks).get();
    expect(tasks.map((task) => task.title), ['Only source task']);
    final habits = await target.select(target.habits).get();
    expect(habits.map((habit) => habit.title), ['Read']);
    // Habit history must survive a replace, not just the habit itself.
    final entries = await target.select(target.habitEntries).get();
    expect(entries.single.value, 1);
    expect(entries.single.date, DateTime(2026, 12, 1));
    final skips = await target.select(target.habitSkips).get();
    expect(skips.single.reason, 'Recovery');
    expect(skips.single.date, DateTime(2026, 12, 2));
    expect(
      (await target.select(target.journalEntries).get()).single.bestMoment,
      'Source journal',
    );

    // The safety copy contains the data that was replaced.
    final safety = await manager.read(summary.safetyBackupPath!);
    expect(
      safety.data['tasks']!.single['title'],
      'Local task',
    );
  });

  test('a bad row rolls the whole replace back', () async {
    final source = freshDatabase();
    await seedTask(source, 'Valid task');
    final document = await BackupDocument.capture(source);
    final brokenJson = jsonDecode(document.encode()) as Map<String, dynamic>;
    final brokenTasks =
        (brokenJson['data'] as Map<String, dynamic>)['tasks'] as List;
    (brokenTasks.single as Map<String, dynamic>).remove('title');
    final broken = BackupDocument.decode(jsonEncode(brokenJson));

    final target = freshDatabase();
    await seedTask(target, 'Keep me');

    await expectLater(
      BackupImporter(target).apply(broken, mode: ImportMode.replace),
      throwsA(isA<BackupValidationException>()),
    );

    final tasks = await target.select(target.tasks).get();
    expect(tasks.single.title, 'Keep me');
  });
}

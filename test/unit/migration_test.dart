import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/data/database/app_database.dart';

import '../support/legacy_database.dart';

/// These tests build a database with a previously shipped schema, seed real
/// rows, then open [AppDatabase] so the production `onUpgrade` code runs.
///
/// Every shipped schema version has a fixture. v3 was captured before the app
/// moved to v4, so each upgrade path is exercised against real historical rows.
void main() {
  for (final version in [1, 2, 3]) {
    group('migration from schema v$version', () {
      late AppDatabase database;

      setUp(() {
        database = AppDatabase.forTesting(
          LegacyDatabase.create(version: version),
        );
      });

      tearDown(() async => database.close());

      test('upgrades to the current schema version', () async {
        await database.customSelect('SELECT 1').get();
        final row = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(row.read<int>('user_version'), database.schemaVersion);
      });

      test('preserves tasks, hours, mood, journal and goals', () async {
        await database.customSelect('SELECT 1').get();

        final task = await database
            .customSelect('SELECT title, notes FROM tasks')
            .getSingle();
        expect(task.read<String>('title'), 'Legacy task');
        expect(task.read<String>('notes'), 'kept notes');

        final productivity = await database.productivityDao.findByDay(
          LegacyDatabase.seededDay,
        );
        expect(productivity, isNotNull);
        expect(productivity!.usefulHours, 5.0);
        expect(productivity.unproductiveHours, 1.0);
        expect(productivity.note, 'Preserved');

        final mood = await database.moodDao.findByDay(LegacyDatabase.seededDay);
        expect(mood, isNotNull);
        expect(mood!.mood, MoodType.tired);

        final journal = await database.journalDao.findByDay(
          LegacyDatabase.seededDay,
        );
        expect(journal, isNotNull);
        expect(journal!.bestMoment, 'Kept entry');
        expect(journal.reflection, 'grateful');

        final goals = await database.goalDao
            .watchDay(LegacyDatabase.seededDay)
            .first;
        expect(goals, hasLength(1));
        expect(goals.single.goal.type, GoalType.study);
        expect(goals.single.achievedHours, closeTo(1.5, 0.001));
      });

      test('preserves the settings row and adds missing columns', () async {
        await database.customSelect('SELECT 1').get();

        final settings = await database.settingsDao.getSettings();
        expect(settings, isNotNull);
        expect(settings!.username, 'Legacy Anna');
        expect(settings.onboardingDone, isTrue);
        expect(settings.themeMode, ThemePreference.system);
        expect(settings.taskReminders, isTrue);
        expect(settings.journalReminder, isTrue);
        expect(settings.moodReminder, isFalse);
        // v2 and later stored a custom time; v1 receives the column default.
        expect(settings.reminderTime, version >= 2 ? '07:30' : '20:00');
      });

      test(
        'keeps every historical progress session and adds null keys',
        () async {
          await database.customSelect('SELECT 1').get();

          final rows = await database
              .customSelect(
                'SELECT achieved_hours, session_key FROM goal_progress ORDER BY id',
              )
              .get();
          expect(rows, hasLength(2));
          expect(rows.map((row) => row.read<double>('achieved_hours')), [
            0.5,
            1.0,
          ]);
          expect(
            rows.map((row) => row.readNullable<String>('session_key')),
            everyElement(isNull),
          );
        },
      );

      test('seeds default achievements and creates query indexes', () async {
        await database.customSelect('SELECT 1').get();

        final achievements = await database.achievementDao.getAll();
        expect(achievements, hasLength(3));

        final indexes = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'index' "
              "AND name LIKE 'idx_%'",
            )
            .get();
        final names = indexes.map((row) => row.read<String>('name')).toSet();
        expect(names, contains('idx_tasks_due_date'));
        expect(names, contains('idx_goal_progress_goal'));
        expect(names, contains('idx_goal_progress_session'));
      });
    });
  }
}

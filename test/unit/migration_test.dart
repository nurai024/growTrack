import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/data/database/app_database.dart';

import '../support/legacy_database.dart';

/// These tests build a database with a previously shipped schema, seed real
/// rows, then open [AppDatabase] so the production `onUpgrade` code runs.
///
/// Every shipped schema version has a fixture. v4 was captured verbatim before
/// the Stage 3 schema (v5), v5 is the last pre-Stage-4 schema, and v7 is the
/// last schema before Stage 5's soft-delete columns. Each upgrade path is
/// therefore exercised against real historical rows.
void main() {
  for (final version in [1, 2, 3, 4, 5, 7]) {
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
            .customSelect('SELECT title, notes FROM tasks WHERE id = 1')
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
        if (version >= 5) {
          // v5 already stored one time per category; the upgrade must keep
          // each chosen time instead of overwriting them.
          expect(settings.taskReminderTime, '06:15');
          expect(settings.journalReminderTime, '21:30');
          expect(settings.moodReminderTime, '22:45');
          expect(settings.habitReminderTime, '07:05');
        } else {
          // Older versions copied the legacy single time into every category
          // so an existing user keeps their chosen reminder time.
          expect(settings.taskReminderTime, settings.reminderTime);
          expect(settings.journalReminderTime, settings.reminderTime);
          expect(settings.moodReminderTime, settings.reminderTime);
          expect(settings.habitReminderTime, settings.reminderTime);
        }
        expect(settings.habitReminders, isTrue);
        expect(settings.blockReminders, isTrue);
        expect(settings.focusNotifications, isTrue);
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
        expect(achievements, hasLength(18));
        final codes = achievements.map((row) => row.code).toSet();
        expect(
          codes,
          containsAll([
            'streak_3',
            'study_10',
            'reading_5',
            'focus_10',
            'habit_10',
            'journal_7',
            'journal_streak_7',
          ]),
        );
        // Legacy productive-day badges keep the metric v7 defaults to, while
        // the new badges carry their own metric.
        expect(
          achievements
              .firstWhere((row) => row.code == 'streak_7')
              .metric,
          AchievementMetric.productiveDays,
        );
        expect(
          achievements
              .firstWhere((row) => row.code == 'journal_7')
              .metric,
          AchievementMetric.journalEntries,
        );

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
        expect(names, contains('idx_habit_entries_habit_date'));
        expect(names, contains('idx_long_term_goals_status'));
        expect(names, contains('idx_milestones_goal'));
      });

      test('creates habit and long-term goal tables with expected rows', () async {
        await database.customSelect('SELECT 1').get();

        final habits = await database
            .customSelect('SELECT COUNT(*) AS count FROM habits')
            .getSingle();
        final goals = await database
            .customSelect('SELECT COUNT(*) AS count FROM long_term_goals')
            .getSingle();
        // v5 already had these tables and rows; earlier versions must get them
        // empty rather than partially populated.
        expect(habits.read<int>('count'), version >= 5 ? 1 : 0);
        expect(goals.read<int>('count'), version >= 5 ? 1 : 0);

        // Migrated tasks get an explicit reminder sentinel, not a surprise
        // alarm at midnight.
        final reminder = await database
            .customSelect('SELECT reminder_minutes FROM tasks WHERE id = 1')
            .getSingle();
        expect(reminder.read<int>('reminder_minutes'), -1);
      });

      if (version >= 5) {
        test('preserves v5 habits, goals and their history', () async {
          await database.customSelect('SELECT 1').get();

          final habit = await database
              .customSelect(
                'SELECT title, weekdays, target_value FROM habits WHERE id = 1',
              )
              .getSingle();
          expect(habit.read<String>('title'), 'Read 20 pages');
          expect(habit.read<int>('weekdays'), 127);
          expect(habit.read<double>('target_value'), 1.0);

          final entries = await database
              .customSelect(
                'SELECT value FROM habit_entries WHERE habit_id = 1',
              )
              .get();
          expect(entries, hasLength(1));
          expect(entries.single.read<double>('value'), 1.0);

          final goal = await database
              .customSelect(
                'SELECT title, target_value, manual_progress '
                'FROM long_term_goals WHERE id = 1',
              )
              .getSingle();
          expect(goal.read<String>('title'), 'Read 12 books');
          expect(goal.read<double>('target_value'), 12.0);
          expect(goal.read<double>('manual_progress'), 4.0);

          final milestone = await database
              .customSelect(
                'SELECT title, is_completed FROM milestones WHERE goal_id = 1',
              )
              .getSingle();
          expect(milestone.read<String>('title'), 'First book');
          expect(milestone.read<int>('is_completed'), 1);
        });

        test('upgrades journal reflection columns and weekly reflections', () async {
          await database.customSelect('SELECT 1').get();

          final journal = await database
              .customSelect(
                'SELECT best_moment, learned, reflection, gratitude, '
                'daily_learning, energy_level, guided_reflection '
                'FROM journal_entries WHERE id = 1',
              )
              .getSingle();
          expect(journal.read<String>('best_moment'), 'Kept entry');
          expect(journal.read<String>('learned'), 'migration');
          expect(journal.read<String>('reflection'), 'grateful');
          // New columns are additive: legacy text stays, defaults are sane.
          expect(journal.read<String>('gratitude'), '');
          expect(journal.read<String>('daily_learning'), '');
          expect(journal.read<int>('energy_level'), 3);
          expect(journal.read<String>('guided_reflection'), '');

          final weekly = await database
              .customSelect('SELECT COUNT(*) AS count FROM weekly_reflections')
              .getSingle();
          expect(weekly.read<int>('count'), 0);
        });

        test('keeps the three Stage 3 badges and adds metric defaults', () async {
          await database.customSelect('SELECT 1').get();

          final legacy = await database
              .customSelect(
                'SELECT metric, threshold_days, unlocked_at FROM achievements '
                "WHERE code = 'streak_3'",
              )
              .getSingle();
          expect(legacy.read<int>('threshold_days'), 3);
          expect(legacy.read<int>('metric'), 0);
          expect(legacy.readNullable<int>('unlocked_at'), isNull);

          final count = await database
              .customSelect('SELECT COUNT(*) AS count FROM achievements')
              .getSingle();
          expect(count.read<int>('count'), 18);
        });
      }

      if (version == 7) {
        test('adds soft-delete columns without changing v7 data', () async {
          await database.customSelect('SELECT 1').get();

          final columns = await database
              .customSelect('PRAGMA table_info(journal_entries)')
              .get();
          expect(
            columns.map((row) => row.read<String>('name')),
            contains('deleted_at'),
          );
          final goalColumns = await database
              .customSelect('PRAGMA table_info(long_term_goals)')
              .get();
          expect(
            goalColumns.map((row) => row.read<String>('name')),
            contains('deleted_at'),
          );
          final milestoneColumns = await database
              .customSelect('PRAGMA table_info(milestones)')
              .get();
          expect(
            milestoneColumns.map((row) => row.read<String>('name')),
            contains('deleted_at'),
          );

          // Existing rows are live data, so every new column starts null.
          for (final table in [
            'journal_entries',
            'long_term_goals',
            'milestones',
          ]) {
            final deleted = await database
                .customSelect(
                  'SELECT deleted_at FROM $table WHERE deleted_at IS NOT NULL',
                )
                .get();
            expect(deleted, isEmpty);
          }

          final achievement = await database
              .customSelect(
                "SELECT metric FROM achievements WHERE code = 'journal_7'",
              )
              .getSingle();
          expect(achievement.read<int>('metric'), 5);
        });
      }

      if (version == 4) {
        test(
          'preserves v4 recurrence, planner blocks and focus sessions',
          () async {
            await database.customSelect('SELECT 1').get();

            final recurrence = await database
                .customSelect(
                  'SELECT title, recurrence_kind, recurrence_weekdays, '
                  'recurrence_source_id FROM tasks WHERE id = 2',
                )
                .getSingle();
            expect(recurrence.read<String>('title'), 'Weekly review');
            expect(recurrence.read<int>('recurrence_kind'), 2);
            expect(recurrence.read<int>('recurrence_weekdays'), 32);

            final occurrence = await database
                .customSelect(
                  'SELECT recurrence_source_id FROM tasks WHERE id = 3',
                )
                .getSingle();
            expect(occurrence.read<int>('recurrence_source_id'), 2);

            final block = await database
                .customSelect(
                  'SELECT title, start_minute, reminder_minutes, note '
                  'FROM schedule_blocks',
                )
                .getSingle();
            expect(block.read<String>('title'), 'Deep work');
            expect(block.read<int>('start_minute'), 480);
            expect(block.read<int>('reminder_minutes'), 10);
            expect(block.read<String>('note'), 'kept block');

            final focus = await database
                .customSelect(
                  'SELECT planned_seconds, elapsed_seconds, status '
                  'FROM focus_sessions',
                )
                .getSingle();
            expect(focus.read<int>('planned_seconds'), 1500);
            expect(focus.read<int>('elapsed_seconds'), 1500);
            expect(focus.read<int>('status'), 2);
          },
        );
      }
    });
  }
}

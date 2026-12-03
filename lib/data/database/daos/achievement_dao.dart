import 'package:drift/drift.dart';

import '../../../core/constants/enums.dart';
import '../app_database.dart';

import '../tables.dart';

part 'achievement_dao.g.dart';

/// The seeded badge catalogue. Order is stable and codes are unique, so
/// [AchievementDao.seedDefaults] can add newly introduced badges to an existing
/// install without touching rows the user has already unlocked.
const List<AchievementsCompanion> _defaultAchievements = [
  // Growth: productive days.
  AchievementsCompanion(
    code: Value('streak_3'),
    title: Value('First Steps'),
    description: Value('3 productive days'),
    thresholdDays: Value(3),
    metric: Value(AchievementMetric.productiveDays),
  ),
  AchievementsCompanion(
    code: Value('streak_7'),
    title: Value('One Week Strong'),
    description: Value('7 productive days'),
    thresholdDays: Value(7),
    metric: Value(AchievementMetric.productiveDays),
  ),
  AchievementsCompanion(
    code: Value('streak_30'),
    title: Value('Growth Master'),
    description: Value('30 productive days'),
    thresholdDays: Value(30),
    metric: Value(AchievementMetric.productiveDays),
  ),
  // Learning: hours logged against Study and Reading goals.
  AchievementsCompanion(
    code: Value('study_10'),
    title: Value('Study Sprint'),
    description: Value('10 study hours logged'),
    thresholdDays: Value(10),
    metric: Value(AchievementMetric.studyHours),
  ),
  AchievementsCompanion(
    code: Value('study_50'),
    title: Value('Deep Scholar'),
    description: Value('50 study hours logged'),
    thresholdDays: Value(50),
    metric: Value(AchievementMetric.studyHours),
  ),
  AchievementsCompanion(
    code: Value('study_100'),
    title: Value('Master Student'),
    description: Value('100 study hours logged'),
    thresholdDays: Value(100),
    metric: Value(AchievementMetric.studyHours),
  ),
  AchievementsCompanion(
    code: Value('reading_5'),
    title: Value('Page Turner'),
    description: Value('5 reading hours logged'),
    thresholdDays: Value(5),
    metric: Value(AchievementMetric.readingHours),
  ),
  AchievementsCompanion(
    code: Value('reading_25'),
    title: Value('Bookworm'),
    description: Value('25 reading hours logged'),
    thresholdDays: Value(25),
    metric: Value(AchievementMetric.readingHours),
  ),
  // Focus: completed focus sessions.
  AchievementsCompanion(
    code: Value('focus_10'),
    title: Value('Focus Rookie'),
    description: Value('10 focus sessions completed'),
    thresholdDays: Value(10),
    metric: Value(AchievementMetric.focusSessions),
  ),
  AchievementsCompanion(
    code: Value('focus_50'),
    title: Value('Deep Worker'),
    description: Value('50 focus sessions completed'),
    thresholdDays: Value(50),
    metric: Value(AchievementMetric.focusSessions),
  ),
  AchievementsCompanion(
    code: Value('focus_200'),
    title: Value('Flow State'),
    description: Value('200 focus sessions completed'),
    thresholdDays: Value(200),
    metric: Value(AchievementMetric.focusSessions),
  ),
  // Habits: completed check-ins.
  AchievementsCompanion(
    code: Value('habit_10'),
    title: Value('Habit Starter'),
    description: Value('10 habit check-ins'),
    thresholdDays: Value(10),
    metric: Value(AchievementMetric.habitCheckins),
  ),
  AchievementsCompanion(
    code: Value('habit_50'),
    title: Value('Ritual Builder'),
    description: Value('50 habit check-ins'),
    thresholdDays: Value(50),
    metric: Value(AchievementMetric.habitCheckins),
  ),
  AchievementsCompanion(
    code: Value('habit_200'),
    title: Value('Habit Master'),
    description: Value('200 habit check-ins'),
    thresholdDays: Value(200),
    metric: Value(AchievementMetric.habitCheckins),
  ),
  // Reflection: journal volume and consistency.
  AchievementsCompanion(
    code: Value('journal_7'),
    title: Value('Dear Diary'),
    description: Value('7 journal entries'),
    thresholdDays: Value(7),
    metric: Value(AchievementMetric.journalEntries),
  ),
  AchievementsCompanion(
    code: Value('journal_30'),
    title: Value('Reflective Mind'),
    description: Value('30 journal entries'),
    thresholdDays: Value(30),
    metric: Value(AchievementMetric.journalEntries),
  ),
  AchievementsCompanion(
    code: Value('journal_streak_7'),
    title: Value('Seven Days of Clarity'),
    description: Value('7 journal days in a row'),
    thresholdDays: Value(7),
    metric: Value(AchievementMetric.journalStreak),
  ),
  AchievementsCompanion(
    code: Value('journal_streak_30'),
    title: Value('Daily Reflector'),
    description: Value('30 journal days in a row'),
    thresholdDays: Value(30),
    metric: Value(AchievementMetric.journalStreak),
  ),
];

@DriftAccessor(tables: [Achievements])
class AchievementDao extends DatabaseAccessor<AppDatabase>
    with _$AchievementDaoMixin {
  AchievementDao(super.db);

  Stream<List<Achievement>> watchAll() => (select(
    achievements,
  )..orderBy([(a) => OrderingTerm(expression: a.thresholdDays)])).watch();

  Future<List<Achievement>> getAll() => (select(
    achievements,
  )..orderBy([(a) => OrderingTerm(expression: a.thresholdDays)])).get();

  /// Unlocks every badge whose real counter has reached its threshold and
  /// returns the badges that were newly unlocked, so the UI can celebrate each
  /// one exactly once.
  Future<List<Achievement>> syncMetrics(Map<AchievementMetric, int> values) async {
    final locked = await (select(
      achievements,
    )..where((a) => a.unlockedAt.isNull())).get();
    final unlocked = <Achievement>[];
    final now = DateTime.now();
    for (final achievement in locked) {
      final current = values[achievement.metric] ?? 0;
      if (current >= achievement.thresholdDays) {
        await (update(achievements)..where((a) => a.id.equals(achievement.id)))
            .write(AchievementsCompanion(unlockedAt: Value(now)));
        unlocked.add(achievement.copyWith(unlockedAt: Value(now)));
      }
    }
    return unlocked;
  }

  /// Convenience used by the background worker, which only recomputes the
  /// productive-day counter.
  Future<List<Achievement>> unlockForProductiveDays(int totalDays) =>
      syncMetrics({AchievementMetric.productiveDays: totalDays});

  Future<void> resetUnlocks() =>
      update(achievements).write(const AchievementsCompanion(
        unlockedAt: Value(null),
      ));

  /// Inserts any badge that is missing since the last release. Existing rows are
  /// left untouched, so unlocked dates and custom progress survive upgrades.
  Future<void> seedDefaults() async {
    await batch((batch) {
      batch.insertAll(
        achievements,
        _defaultAchievements,
        mode: InsertMode.insertOrIgnore,
      );
    });
  }
}

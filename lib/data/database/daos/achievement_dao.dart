import 'package:drift/drift.dart';

import '../app_database.dart';

import '../tables.dart';

part 'achievement_dao.g.dart';

@DriftAccessor(tables: [Achievements])
class AchievementDao extends DatabaseAccessor<AppDatabase>
    with _$AchievementDaoMixin {
  AchievementDao(super.db);

  Stream<List<Achievement>> watchAll() => (select(achievements)
        ..orderBy([(a) => OrderingTerm(expression: a.thresholdDays)]))
      .watch();

  Future<List<Achievement>> getAll() => (select(achievements)
        ..orderBy([(a) => OrderingTerm(expression: a.thresholdDays)]))
      .get();

  /// Returns the achievements that were newly unlocked.
  Future<List<Achievement>> unlockForProductiveDays(int totalDays) async {
    final locked = await (select(achievements)
          ..where((a) => a.unlockedAt.isNull()))
        .get();
    final unlocked = <Achievement>[];
    final now = DateTime.now();
    for (final achievement in locked) {
      if (totalDays >= achievement.thresholdDays) {
        await (update(achievements)..where((a) => a.id.equals(achievement.id)))
            .write(AchievementsCompanion(unlockedAt: Value(now)));
        unlocked.add(achievement.copyWith(unlockedAt: Value(now)));
      }
    }
    return unlocked;
  }

  Future<void> resetUnlocks() =>
      update(achievements).write(const AchievementsCompanion(
        unlockedAt: Value(null),
      ));

  Future<void> seedDefaults() async {
    final existing = await getAll();
    if (existing.isNotEmpty) return;
    await batch((batch) {
      batch.insertAll(achievements, [
        AchievementsCompanion.insert(
          code: 'streak_3',
          title: 'First Steps',
          description: '3 productive days',
          thresholdDays: 3,
        ),
        AchievementsCompanion.insert(
          code: 'streak_7',
          title: 'One Week Strong',
          description: '7 productive days',
          thresholdDays: 7,
        ),
        AchievementsCompanion.insert(
          code: 'streak_30',
          title: 'Growth Master',
          description: '30 productive days',
          thresholdDays: 30,
        ),
      ]);
    });
  }
}

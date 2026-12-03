import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/data/database/app_database.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async => database.close());

  test('seeds every badge with a real metric and stays idempotent', () async {
    final all = await database.achievementDao.getAll();
    expect(all, hasLength(18));
    expect(
      all.map((row) => row.metric).toSet(),
      containsAll(AchievementMetric.values),
    );

    // Opening the app again must not duplicate or reset badges.
    await database.achievementDao.seedDefaults();
    expect(await database.achievementDao.getAll(), hasLength(18));
  });

  test('unlocks only the badges whose threshold was actually reached', () async {
    final unlocked = await database.achievementDao.syncMetrics({
      AchievementMetric.habitCheckins: 10,
      AchievementMetric.journalEntries: 6,
      AchievementMetric.focusSessions: 9,
    });

    expect(unlocked.map((row) => row.code), ['habit_10']);
    expect(unlocked.single.unlockedAt, isNotNull);
  });

  test('does not report the same unlock twice', () async {
    await database.achievementDao.syncMetrics({
      AchievementMetric.productiveDays: 7,
    });

    final again = await database.achievementDao.syncMetrics({
      AchievementMetric.productiveDays: 7,
    });
    expect(again, isEmpty);

    final unlocked = (await database.achievementDao.getAll())
        .where((row) => row.unlockedAt != null)
        .map((row) => row.code)
        .toSet();
    expect(unlocked, {'streak_3', 'streak_7'});
  });

  test('resetUnlocks preserves the badge catalogue', () async {
    await database.achievementDao.syncMetrics({
      AchievementMetric.journalStreak: 30,
    });
    await database.achievementDao.resetUnlocks();

    final all = await database.achievementDao.getAll();
    expect(all, hasLength(18));
    expect(all.every((row) => row.unlockedAt == null), isTrue);
  });
}

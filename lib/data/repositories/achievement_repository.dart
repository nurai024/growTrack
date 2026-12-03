import '../../core/constants/app_constants.dart';
import '../../core/constants/enums.dart';
import '../../domain/streak_calculator.dart';
import '../database/app_database.dart';
import '../database/daos/achievement_dao.dart';

/// Achievements plus the streak numbers that drive them.
class AchievementOverview {
  const AchievementOverview({required this.achievements, required this.streak});

  final List<Achievement> achievements;
  final StreakResult streak;

  int get unlockedCount =>
      achievements.where((a) => a.unlockedAt != null).length;
}

class AchievementRepository {
  AchievementRepository(this._dao);

  final AchievementDao _dao;

  Stream<List<Achievement>> watchAll() => _dao.watchAll();

  Future<List<Achievement>> all() => _dao.getAll();

  /// Persists newly reached achievements and returns them so the UI can show a
  /// celebration dialog.
  Future<List<Achievement>> syncUnlocks(StreakResult streak) =>
      _dao.unlockForProductiveDays(streak.totalProductiveDays);

  /// Unlocks every badge whose real metric value passed its threshold.
  Future<List<Achievement>> syncMetrics(Map<AchievementMetric, int> values) =>
      _dao.syncMetrics(values);

  static StreakResult streakFor(
    Map<DateTime, double> dailyPercentages, {
    DateTime? today,
  }) {
    final productiveDays = dailyPercentages.entries
        .where((entry) => entry.value >= AppConstants.productiveDayThreshold)
        .map((entry) => entry.key)
        .toSet();
    return StreakCalculator.compute(productiveDays, today: today);
  }
}

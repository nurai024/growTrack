import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/achievement_repository.dart';
import '../../../domain/streak_calculator.dart';
import '../../productivity/application/productivity_providers.dart';

class AchievementsData {
  const AchievementsData({
    required this.achievements,
    required this.streak,
    required this.newlyUnlocked,
    required this.metrics,
  });

  final List<Achievement> achievements;
  final StreakResult streak;
  final List<Achievement> newlyUnlocked;

  /// Current value of every metric, so progress can be shown transparently
  /// instead of only as a percentage bar.
  final Map<AchievementMetric, int> metrics;

  int get unlockedCount =>
      achievements.where((item) => item.unlockedAt != null).length;

  bool get isEmpty => achievements.isEmpty;

  int valueFor(Achievement achievement) =>
      metrics[achievement.metric] ?? 0;

  double progressFor(Achievement achievement) {
    if (achievement.thresholdDays <= 0) return 0;
    return (valueFor(achievement) / achievement.thresholdDays)
        .clamp(0, 1)
        .toDouble();
  }

  /// Badges grouped by metric family, preserving the seeded order.
  Map<String, List<Achievement>> get grouped {
    final groups = <String, List<Achievement>>{};
    for (final achievement in achievements) {
      groups.putIfAbsent(achievement.metric.group, () => []).add(achievement);
    }
    return groups;
  }
}

/// Computes every badge counter from stored rows, persists newly reached
/// badges and returns them so the UI can celebrate each one once.
final achievementsProvider = FutureProvider<AchievementsData>((ref) async {
  final percentages = await ref.watch(percentagesProvider.future);
  final repository = ref.watch(achievementRepositoryProvider);
  final streak = AchievementRepository.streakFor(percentages);

  final journal = await ref.watch(journalRepositoryProvider).all();
  final goalHours = await ref
      .watch(goalRepositoryProvider)
      .achievedHoursByType();
  final focusSessions = await ref
      .watch(focusRepositoryProvider)
      .completedSessionCount();
  final habitCheckins = await ref
      .watch(habitRepositoryProvider)
      .totalCompletedEntries();

  final journalDates = journal
      .map((entry) => AppDate.dateOnly(entry.date))
      .toSet();

  final metrics = <AchievementMetric, int>{
    AchievementMetric.productiveDays: streak.totalProductiveDays,
    AchievementMetric.studyHours: (goalHours[GoalType.study] ?? 0).floor(),
    AchievementMetric.readingHours: (goalHours[GoalType.reading] ?? 0).floor(),
    AchievementMetric.focusSessions: focusSessions,
    AchievementMetric.habitCheckins: habitCheckins,
    AchievementMetric.journalEntries: journal.length,
    AchievementMetric.journalStreak: StreakCalculator.compute(
      journalDates,
    ).longest,
  };

  final newlyUnlocked = await repository.syncMetrics(metrics);
  final achievements = await repository.all();

  return AchievementsData(
    achievements: achievements,
    streak: streak,
    newlyUnlocked: newlyUnlocked,
    metrics: metrics,
  );
});

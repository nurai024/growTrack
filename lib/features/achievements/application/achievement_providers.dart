import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  });

  final List<Achievement> achievements;
  final StreakResult streak;
  final List<Achievement> newlyUnlocked;

  int get unlockedCount =>
      achievements.where((item) => item.unlockedAt != null).length;

  bool get isEmpty => achievements.isEmpty;
}

/// Computes streaks from stored productivity and persists any achievement that
/// has just been reached. Returns the newly unlocked ones so the UI can
/// celebrate them exactly once.
final achievementsProvider = FutureProvider<AchievementsData>((ref) async {
  final percentages = await ref.watch(percentagesProvider.future);
  final repository = ref.watch(achievementRepositoryProvider);
  final streak = AchievementRepository.streakFor(percentages);
  final newlyUnlocked = await repository.syncUnlocks(streak);
  final achievements = await repository.all();

  return AchievementsData(
    achievements: achievements,
    streak: streak,
    newlyUnlocked: newlyUnlocked,
  );
});

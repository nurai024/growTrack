import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/enums.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/database/app_database.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/progress_ring.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/achievement_providers.dart';

class AchievementsScreen extends ConsumerStatefulWidget {
  const AchievementsScreen({super.key});

  @override
  ConsumerState<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends ConsumerState<AchievementsScreen> {
  String? _celebrated;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(achievementsProvider);

    ref.listen(achievementsProvider, (previous, next) {
      final value = next.value;
      if (value == null || value.newlyUnlocked.isEmpty) return;
      final unlocked = value.newlyUnlocked.first;
      if (_celebrated == unlocked.code) return;
      _celebrated = unlocked.code;
      _showCelebration(unlocked);
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Achievements'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: GrowBackground(
        child: SafeArea(
          top: false,
          child: AsyncStateView<AchievementsData>(
            value: data,
            loadingLabel: 'Counting your real progress',
            onRetry: () => ref.invalidate(achievementsProvider),
            builder: (value) => ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                _StreakHero(data: value),
                const SizedBox(height: AppSpacing.lg),
                for (final entry in value.grouped.entries) ...[
                  SectionHeader(entry.key),
                  for (final achievement in entry.value)
                    _AchievementCard(
                      achievement: achievement,
                      current: value.valueFor(achievement),
                      progress: value.progressFor(achievement),
                    ),
                ],
                const SizedBox(height: AppSpacing.md),
                _CalculationNote(metrics: value.metrics),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showCelebration(Achievement achievement) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(
            Icons.emoji_events_rounded,
            size: 44,
            color: AppPalette.warning,
          ),
          title: Text(achievement.title),
          content: Text(
            '${achievement.description} reached. Keep the streak alive!',
            textAlign: TextAlign.center,
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Nice'),
            ),
          ],
        ),
      );
    });
  }
}

class _StreakHero extends StatelessWidget {
  const _StreakHero({required this.data});

  final AchievementsData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final streak = data.streak;

    return GlassCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppPalette.warning.withValues(alpha: 0.22),
          theme.colorScheme.surfaceContainer.withValues(alpha: 0.9),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              ProgressRing(
                progress: (streak.current / 30).clamp(0, 1).toDouble(),
                size: 104,
                strokeWidth: 10,
                gradientColors: [AppPalette.warning, AppPalette.danger],
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${streak.current}',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text('days', style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      streak.current > 0
                          ? 'You are on a streak'
                          : 'Start a streak today',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      streak.current > 0
                          ? 'Log useful hours today to keep it going.'
                          : 'Track a day above 60% to begin.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        PillLabel(
                          label: 'Best ${streak.longest}d',
                          icon: Icons.emoji_events_outlined,
                          color: colors.warning,
                        ),
                        PillLabel(
                          label: '${streak.weekly} week streak',
                          icon: Icons.calendar_view_week_rounded,
                          color: colors.accentGradient.first,
                        ),
                        PillLabel(
                          label: '${streak.monthly} month streak',
                          icon: Icons.calendar_month_rounded,
                          color: colors.accentGradient.last,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Productive days',
                  value: '${streak.totalProductiveDays}',
                  icon: Icons.check_circle_outline_rounded,
                  accent: colors.success,
                ),
              ),
              Expanded(
                child: StatTile(
                  label: 'Badges unlocked',
                  value: '${data.unlockedCount}/${data.achievements.length}',
                  icon: Icons.military_tech_outlined,
                  accent: colors.warning,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({
    required this.achievement,
    required this.current,
    required this.progress,
  });

  final Achievement achievement;
  final int current;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unlocked = achievement.unlockedAt != null;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.92, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: GlassCard(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        borderColor: unlocked
            ? AppPalette.warning.withValues(alpha: 0.5)
            : null,
        child: Row(
          children: [
            Container(
              height: 56,
              width: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: unlocked
                    ? const LinearGradient(
                        colors: [AppPalette.warning, AppPalette.danger],
                      )
                    : null,
                color: unlocked
                    ? null
                    : theme.colorScheme.surfaceContainerHighest,
              ),
              child: Icon(
                unlocked
                    ? Icons.emoji_events_rounded
                    : Icons.lock_outline_rounded,
                color: unlocked
                    ? Colors.white
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(achievement.title, style: theme.textTheme.titleSmall),
                  Text(
                    achievement.description,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    child: LinearProgressIndicator(
                      value: unlocked ? 1 : progress,
                      minHeight: 6,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  unlocked
                      ? 'Unlocked'
                      : '$current/${achievement.thresholdDays} '
                            '${achievement.metric.unit}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: unlocked
                        ? AppPalette.warning
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (achievement.unlockedAt != null)
                  Text(
                    Formatters.dayMonth(achievement.unlockedAt!),
                    style: theme.textTheme.labelSmall,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CalculationNote extends StatelessWidget {
  const _CalculationNote({required this.metrics});

  final Map<AchievementMetric, int> metrics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How progress is counted', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          for (final metric in AchievementMetric.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                '${metric.unit}: ${metrics[metric] ?? 0} · ${metric.description}',
                style: theme.textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Counters are recalculated from stored rows every time you open '
            'this screen. No badge is awarded for data that is not there.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

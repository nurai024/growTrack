import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/navigation/app_navigation.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/repositories/goal_repository.dart';
import '../../../../data/repositories/mood_repository.dart';
import '../../../../shared/widgets/app_widgets.dart';
import '../../../../shared/widgets/glass_card.dart';
import '../../../../shared/widgets/progress_ring.dart';
import '../../application/dashboard_providers.dart';

/// Big hero card: animated ring, level badge and today's numbers.
class ProductivityHero extends StatelessWidget {
  const ProductivityHero({required this.snapshot, super.key});

  final DashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final level = snapshot.level;
    final media = MediaQuery.of(context);
    // Landscape phones have little vertical room. A compact, horizontal hero
    // keeps the numbers visible instead of pushing them below the fold.
    final compact = media.orientation == Orientation.landscape;
    final ringSize = compact ? 132.0 : 186.0;

    final header = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Today\'s productivity', style: theme.textTheme.bodySmall),
              const SizedBox(height: AppSpacing.xs),
              LevelBadge(level: level, dense: compact),
            ],
          ),
        ),
        Text(
          Formatters.dayMonth(snapshot.day),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final ring = ProgressRing(
      progress: snapshot.percentage / 100,
      size: ringSize,
      strokeWidth: compact ? 12 : 16,
      gradientColors: [level.color, colors.accentGradient.last],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${snapshot.percentage.toStringAsFixed(0)}%',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: compact ? 30 : 40,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            snapshot.hasTrackedToday
                ? '${Formatters.hours(snapshot.usefulHours)} useful hours'
                : 'Not tracked yet',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );

    return GlassCard(
      padding: EdgeInsets.all(compact ? AppSpacing.lg : AppSpacing.xl),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          level.color.withValues(alpha: 0.22),
          theme.colorScheme.surfaceContainer.withValues(alpha: 0.9),
        ],
      ),
      child: compact
          ? Column(
              children: [
                header,
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    ring,
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Text(
                        level.description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            )
          : Column(
              children: [
                header,
                const SizedBox(height: AppSpacing.lg),
                ring,
                const SizedBox(height: AppSpacing.lg),
                Text(
                  level.description,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
    );
  }
}

class StatsRow extends StatelessWidget {
  const StatsRow({required this.snapshot, super.key});

  final DashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final colors = context.gtColors;
    final tiles = <Widget>[
      StatTile(
        label: 'Useful hours',
        value: Formatters.hours(snapshot.usefulHours),
        icon: Icons.timelapse_rounded,
        accent: colors.accentGradient.first,
      ),
      StatTile(
        label: 'Done today',
        value: '${snapshot.completedTasksToday}',
        icon: Icons.task_alt_rounded,
        accent: colors.success,
      ),
      StatTile(
        label: 'Day streak',
        value: '${snapshot.streak.current}',
        icon: Icons.local_fire_department_rounded,
        accent: colors.warning,
      ),
      StatTile(
        label: 'Open tasks',
        value: '${snapshot.openTasks}',
        icon: Icons.pending_actions_rounded,
        accent: colors.moodColors[1]!,
      ),
    ];

    // Two columns on phones, one on very narrow surfaces. This keeps labels
    // readable with large text scaling and in split-screen instead of squeezing
    // four tiles into one unreadable row.
    return GlassCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth < 320
              ? 1
              : (constraints.maxWidth >= 600 ? 4 : 2);
          final tileWidth =
              (constraints.maxWidth - AppSpacing.md * (columns - 1)) / columns;
          return Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              for (final tile in tiles) SizedBox(width: tileWidth, child: tile),
            ],
          );
        },
      ),
    );
  }
}

class MoodAndGoalsRow extends StatelessWidget {
  const MoodAndGoalsRow({required this.mood, required this.goals, super.key});

  final MoodDay? mood;
  final List<GoalWithProgress> goals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final overall = goals.isEmpty
        ? 0.0
        : goals.fold<double>(0, (sum, goal) => sum + goal.ratio) / goals.length;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: GlassCard(
              onTap: () => AppNavigation.push(context, Routes.mood),
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mood', style: theme.textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    mood?.mood.emoji ?? '—',
                    style: const TextStyle(fontSize: 34),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    mood?.mood.label ?? 'Log your mood',
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: GlassCard(
              onTap: () => AppNavigation.push(context, Routes.goals),
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Daily goals', style: theme.textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    goals.isEmpty ? 'Not set' : '${(overall * 100).round()}%',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: overall),
                      duration: const Duration(milliseconds: 700),
                      builder: (context, value, _) =>
                          LinearProgressIndicator(value: value, minHeight: 8),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    goals.isEmpty
                        ? 'Tap to set targets'
                        : '${goals.where((goal) => goal.ratio >= 1).length} of ${goals.length} complete',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Network card. Shows a cached quote with a clear badge when offline.
class QuoteCard extends ConsumerWidget {
  const QuoteCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final quote = ref.watch(dailyQuoteProvider);

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.format_quote_rounded,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text('Daily motivation', style: theme.textTheme.titleMedium),
              const Spacer(),
              if (quote.value?.fromCache ?? false)
                const PillLabel(
                  label: 'Cached',
                  icon: Icons.cloud_off_rounded,
                  color: AppPalette.warning,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          quote.when(
            loading: () => const _QuoteSkeleton(),
            error: (error, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No quote available offline yet.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(dailyQuoteProvider),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Try again'),
                ),
              ],
            ),
            data: (data) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '“${data.text}”',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontStyle: FontStyle.italic,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '— ${data.author}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuoteSkeleton extends StatelessWidget {
  const _QuoteSkeleton();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 12,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        FractionallySizedBox(
          widthFactor: 0.7,
          child: Container(
            height: 12,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
      ],
    );
  }
}

class QuickActions extends StatelessWidget {
  const QuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    final actions = [
      (Icons.view_timeline_rounded, 'Planner', Routes.planner),
      (Icons.timelapse_rounded, 'Log hours', Routes.productivity),
      (Icons.mood_rounded, 'Mood', Routes.mood),
      (Icons.auto_stories_rounded, 'Journal', Routes.journal),
      (Icons.timer_rounded, 'Focus', Routes.pomodoro),
      (Icons.repeat_rounded, 'Habits', Routes.habits),
      (Icons.flag_rounded, 'Goals', Routes.longTermGoals),
      (Icons.calendar_month_rounded, 'Calendar', Routes.calendar),
      (Icons.assessment_outlined, 'Review', Routes.weeklyReview),
      (Icons.emoji_events_rounded, 'Awards', Routes.achievements),
    ];

    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: actions.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (context, index) {
          final (icon, label, route) = actions[index];
          return _QuickAction(
            icon: icon,
            label: label,
            onTap: () => AppNavigation.push(context, route),
          );
        },
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Container(
          width: 88,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: theme.colorScheme.primary),
              const SizedBox(height: AppSpacing.sm),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

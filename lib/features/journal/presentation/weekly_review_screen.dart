import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/encouraging_labels.dart';
import '../../../domain/weekly_review.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/weekly_reflection_providers.dart';
import '../application/weekly_review_providers.dart';

/// Weekly Review: every number here comes from stored rows.
///
/// The page also states how each figure is calculated, so a surprising number
/// can always be traced back to the data that produced it.
class WeeklyReviewScreen extends ConsumerWidget {
  const WeeklyReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly review'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        actions: [
          IconButton(
            tooltip: 'Weekly reflection',
            onPressed: () =>
                AppNavigation.push(context, Routes.weeklyReflection),
            icon: const Icon(Icons.edit_note_rounded),
          ),
        ],
      ),
      body: GrowBackground(
        child: SafeArea(
          top: false,
          child: AsyncStateView<WeeklyReviewSnapshot>(
            value: ref.watch(weeklyReviewProvider),
            loadingLabel: 'Collecting this week',
            onRetry: () => ref.invalidate(weeklyReviewProvider),
            isEmpty: (data) => !data.hasAnyData,
            emptyBuilder: (context) => EmptyView(
              icon: Icons.assessment_outlined,
              title: 'Nothing tracked this week yet',
              message:
                  'Log useful hours, complete a task or check in a habit and '
                  'this review fills in automatically.',
              actionLabel: 'Log today',
              onAction: () =>
                  AppNavigation.push(context, Routes.productivity),
            ),
            builder: (data) => ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                Text(
                  'Week of ${Formatters.dayMonth(data.weekStart)} – '
                  '${Formatters.dayMonth(data.weekEnd)}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                _ProductivityHero(data: data),
                const SizedBox(height: AppSpacing.md),
                _StatsGrid(data: data),
                const SizedBox(height: AppSpacing.lg),
                SectionHeader(
                  'Habits',
                  actionLabel: data.habits.isEmpty
                      ? 'None yet'
                      : '${(data.habitCompletedSlots)}/${data.habitScheduledSlots} days',
                ),
                _HabitSection(data: data),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader('Goals'),
                _GoalSection(data: data),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader('Reflection'),
                _ReflectionSection(data: data),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader('How these numbers work'),
                _CalculationNotes(data: data),
                const SizedBox(height: AppSpacing.lg),
                GradientButton(
                  label: 'Write the weekly reflection',
                  icon: Icons.edit_note_rounded,
                  onPressed: () =>
                      AppNavigation.push(context, Routes.weeklyReflection),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Weeks run Monday to Sunday. Statistics are stored on this '
                  'device and never uploaded.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductivityHero extends StatelessWidget {
  const _ProductivityHero({required this.data});

  final WeeklyReviewSnapshot data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final growth = data.productivityGrowth;

    return GlassCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors.accentGradient.first.withValues(alpha: 0.22),
          theme.colorScheme.surfaceContainer.withValues(alpha: 0.9),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            EncouragingLabels.productivity(data.productivityAverage),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          // Wrap instead of Row so large text sizes and long labels move the
          // comparison pill onto its own line rather than overflowing.
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(
                Formatters.percent(data.productivityAverage, decimals: 1),
                style: theme.textTheme.displaySmall,
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: growth == null
                    ? PillLabel(
                        label: 'Building baseline',
                        icon: Icons.flag_outlined,
                        color: theme.colorScheme.onSurfaceVariant,
                      )
                    : PillLabel(
                        label: Formatters.signedPercent(growth),
                        icon: growth >= 0
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        color: growth >= 0 ? colors.success : colors.warning,
                      ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            data.trackedDays == 0
                ? 'No hours logged this week.'
                : 'Average of ${data.trackedDays} tracked '
                      '${data.trackedDays == 1 ? 'day' : 'days'} · '
                      '${Formatters.hoursShort(data.usefulHours)} useful.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: data.productivityAverage / 100),
              duration: const Duration(milliseconds: 800),
              builder: (context, value, _) =>
                  LinearProgressIndicator(value: value, minHeight: 10),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.data});

  final WeeklyReviewSnapshot data;

  @override
  Widget build(BuildContext context) {
    final colors = context.gtColors;
    final taskDelta = data.taskCompletions - data.previousTaskCompletions;
    final taskCaption = data.previousTaskCompletions == 0 &&
            data.taskCompletions == 0
        ? 'No tasks completed'
        : taskDelta == 0
        ? 'Same as last week'
        : '${taskDelta > 0 ? '+' : ''}$taskDelta vs last week';

    return GlassCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tileWidth = (constraints.maxWidth - AppSpacing.md) / 2;
          return Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              SizedBox(
                width: tileWidth,
                child: StatTile(
                  label: 'Tasks completed',
                  value: '${data.taskCompletions}',
                  caption: taskCaption,
                  icon: Icons.task_alt_rounded,
                  accent: colors.success,
                ),
              ),
              SizedBox(
                width: tileWidth,
                child: StatTile(
                  label: 'Focus time',
                  value: '${data.focusMinutes} min',
                  caption:
                      '${data.focusSessions} ${data.focusSessions == 1 ? 'session' : 'sessions'}',
                  icon: Icons.center_focus_strong_rounded,
                  accent: colors.accentGradient.last,
                ),
              ),
              SizedBox(
                width: tileWidth,
                child: StatTile(
                  label: 'Habit completion',
                  value: data.habitScheduledSlots == 0
                      ? '—'
                      : Formatters.percent(data.habitCompletionRate * 100),
                  caption: data.habitScheduledSlots == 0
                      ? 'No scheduled days'
                      : EncouragingLabels.habitCompletion(
                          data.habitCompletionRate,
                          scheduledDays: data.habitScheduledSlots,
                        ),
                  icon: Icons.repeat_rounded,
                  accent: colors.warning,
                ),
              ),
              SizedBox(
                width: tileWidth,
                child: StatTile(
                  label: 'Journal',
                  value: '${data.journalDays}/7 days',
                  caption: EncouragingLabels.journalConsistency(
                    data.journalDays,
                  ),
                  icon: Icons.auto_stories_rounded,
                  accent: colors.accentGradient.first,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HabitSection extends StatelessWidget {
  const _HabitSection({required this.data});

  final WeeklyReviewSnapshot data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (data.habits.isEmpty) {
      return GlassCard(
        child: Row(
          children: [
            const Icon(Icons.repeat_rounded),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                'No active habits. Habits give this review its consistency '
                'number.',
                style: theme.textTheme.bodySmall,
              ),
            ),
            TextButton(
              onPressed: () =>
                  AppNavigation.push(context, Routes.habits),
              child: const Text('Add'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (final habit in data.habits)
          GlassCard(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        habit.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    Text(
                      habit.scheduledDays == 0
                          ? 'Not scheduled'
                          : '${habit.completedDays}/${habit.scheduledDays}',
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  child: LinearProgressIndicator(
                    value: habit.rate,
                    minHeight: 6,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _GoalSection extends StatelessWidget {
  const _GoalSection({required this.data});

  final WeeklyReviewSnapshot data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    return GlassCard(
      onTap: () => AppNavigation.push(context, Routes.longTermGoals),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${data.activeGoals} active '
                  '${data.activeGoals == 1 ? 'goal' : 'goals'}',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Text(
                data.activeGoals == 0
                    ? 'No goals'
                    : Formatters.percent(data.averageGoalProgress),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colors.accentGradient.first,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            child: LinearProgressIndicator(
              value: (data.averageGoalProgress / 100).clamp(0, 1),
              minHeight: 8,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            data.activeGoals == 0
                ? 'Create a long-term goal to track progress here.'
                : 'Average progress across active goals. '
                      '${EncouragingLabels.goalProgress(data.averageGoalProgress)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              PillLabel(
                label: '${data.goalsCompletedThisWeek} goals completed',
                icon: Icons.flag_rounded,
                color: colors.success,
              ),
              PillLabel(
                label: '${data.milestonesCompletedThisWeek} milestones',
                icon: Icons.checklist_rounded,
                color: colors.accentGradient.last,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReflectionSection extends ConsumerWidget {
  const _ReflectionSection({required this.data});

  final WeeklyReviewSnapshot data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final reflection = ref.watch(
      weeklyReflectionForWeekProvider(data.weekStart),
    );
    final entry = reflection.value;
    final hasEntry = entry != null;

    return GlassCard(
      onTap: () => AppNavigation.push(context, Routes.weeklyReflection),
      child: Row(
        children: [
          Icon(
            hasEntry
                ? Icons.check_circle_outline_rounded
                : Icons.edit_note_rounded,
            color: hasEntry
                ? context.gtColors.success
                : theme.colorScheme.primary,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasEntry
                      ? 'Weekly reflection saved'
                      : 'No weekly reflection yet',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  hasEntry
                      ? 'Energy: ${entry.energyLevel}/5 · Tap to edit'
                      : 'Close the week with three short questions.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

class _CalculationNotes extends StatelessWidget {
  const _CalculationNotes({required this.data});

  final WeeklyReviewSnapshot data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notes = [
      'Productivity average = useful ÷ (useful + unproductive) hours, '
          'averaged over the ${data.trackedDays} days you tracked. Missed days '
          'are not counted as 0%.',
      'Habit completion = completed scheduled days ÷ scheduled days '
          '(${data.habitCompletedSlots} ÷ ${data.habitScheduledSlots}). Rest '
          'days and days not on the schedule are excluded.',
      'Goal progress uses one source per goal (manual, tasks, habit or focus '
          'minutes), so the same work is never counted twice.',
      'Focus time only counts completed focus phases, never breaks.',
    ];
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final note in notes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Icon(
                      Icons.circle,
                      size: 6,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(note, style: theme.textTheme.bodySmall),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

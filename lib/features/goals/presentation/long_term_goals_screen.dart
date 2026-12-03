import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../data/repositories/long_term_goal_repository.dart';
import '../application/long_term_goal_providers.dart';

enum GoalFilter { active, completed, archived }

class LongTermGoalsScreen extends ConsumerStatefulWidget {
  const LongTermGoalsScreen({super.key});

  @override
  ConsumerState<LongTermGoalsScreen> createState() =>
      _LongTermGoalsScreenState();
}

class _LongTermGoalsScreenState extends ConsumerState<LongTermGoalsScreen> {
  GoalFilter _filter = GoalFilter.active;

  @override
  Widget build(BuildContext context) {
    final summaries = ref.watch(goalSummariesProvider);
    final action = ref.watch(goalActionProvider);

    ref.listen(goalActionProvider, (previous, next) {
      final message = next.error ?? next.message;
      if (message == null || message == previous?.message) return;
      showAppSnackBar(context, message, isError: next.error != null);
      ref.read(goalActionProvider.notifier).clearFeedback();
    });

    return AppPage(
      title: 'Long-term goals',
      subtitle: 'Direction, not just today',
      onBack: () => Navigator.of(context).maybePop(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => AppNavigation.push(context, Routes.goalNew),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New goal'),
      ),
      child: AsyncStateView<List<GoalSummary>>(
        value: summaries,
        loadingLabel: 'Loading your goals',
        onRetry: () => ref.invalidate(goalSummariesProvider),
        isEmpty: (data) => data.isEmpty,
        emptyBuilder: (context) => EmptyView(
          icon: Icons.flag_rounded,
          title: 'No long-term goals yet',
          message:
              'Set a direction, break it into milestones, and measure progress '
              'manually or from real tracked activity.',
          actionLabel: 'Create a goal',
          onAction: () => AppNavigation.push(context, Routes.goalNew),
        ),
        builder: (data) {
          final filtered = data.where(_matches).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xxxl,
            ),
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final filter in GoalFilter.values)
                    ChoiceChip(
                      label: Text(_filterLabel(filter)),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (filtered.isEmpty)
                EmptyView(
                  icon: Icons.flag_outlined,
                  title: _emptyTitle(),
                  message: _emptyMessage(),
                )
              else
                for (final summary in filtered)
                  _GoalCard(
                    summary: summary,
                    onTap: () => AppNavigation.push(
                      context,
                      Routes.goalDetail(summary.goal.id),
                    ),
                    busy: action.busy,
                    onComplete: () => ref
                        .read(goalActionProvider.notifier)
                        .setCompleted(
                          summary.goal.id,
                          summary.goal.completedAt == null,
                        ),
                    onRestore: () => ref
                        .read(goalActionProvider.notifier)
                        .setArchived(summary.goal.id, false),
                  ),
            ],
          );
        },
      ),
    );
  }

  bool _matches(GoalSummary summary) {
    final goal = summary.goal;
    return switch (_filter) {
      GoalFilter.active => goal.archivedAt == null && goal.completedAt == null,
      GoalFilter.completed =>
        goal.archivedAt == null && goal.completedAt != null,
      GoalFilter.archived => goal.archivedAt != null,
    };
  }

  String _filterLabel(GoalFilter filter) => switch (filter) {
    GoalFilter.active => 'Active',
    GoalFilter.completed => 'Completed',
    GoalFilter.archived => 'Archived',
  };

  String _emptyTitle() => switch (_filter) {
    GoalFilter.active => 'Nothing active',
    GoalFilter.completed => 'No completed goals yet',
    GoalFilter.archived => 'No archived goals',
  };

  String _emptyMessage() => switch (_filter) {
    GoalFilter.active => 'Create a goal to give your effort a direction.',
    GoalFilter.completed =>
      'Completed goals appear here with their completion date.',
    GoalFilter.archived => 'Archived goals keep their history and can return.',
  };
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.summary,
    required this.onTap,
    required this.busy,
    required this.onComplete,
    required this.onRestore,
  });

  final GoalSummary summary;
  final VoidCallback onTap;
  final bool busy;
  final VoidCallback onComplete;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = summary.goal;
    final progress = summary.progress;
    final completed = goal.completedAt != null;
    final archived = goal.archivedAt != null;
    final overdue =
        goal.deadline != null &&
        !completed &&
        AppDate.dateOnly(goal.deadline!).isBefore(AppDate.today());

    return GlassCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: Icon(
                  goal.category.icon,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.title,
                      style: theme.textTheme.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(goal.category.label, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              if (completed)
                Icon(Icons.verified_rounded, color: context.gtColors.success),
              if (archived)
                const PillLabel(label: 'Archived', color: AppPalette.cyan),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            child: LinearProgressIndicator(
              value: progress.ratio,
              minHeight: 8,
              color: completed ? context.gtColors.success : null,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  progress.progressLabel(goal.unit),
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                Formatters.percent(progress.percent),
                style: theme.textTheme.labelMedium,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (goal.deadline != null)
                PillLabel(
                  label: completed
                      ? 'Completed ${Formatters.dayMonthYear(goal.completedAt!)}'
                      : overdue
                      ? 'Overdue · ${Formatters.dayMonthYear(goal.deadline!)}'
                      : 'Due ${Formatters.dayMonthYear(goal.deadline!)}',
                  icon: Icons.event_outlined,
                  color: overdue
                      ? context.gtColors.danger
                      : theme.colorScheme.primary,
                ),
              if (progress.totalMilestones > 0)
                PillLabel(
                  label:
                      '${progress.completedMilestones}/${progress.totalMilestones} milestones',
                  icon: Icons.flag_outlined,
                  color: theme.colorScheme.secondary,
                ),
              if (archived)
                TextButton(
                  onPressed: busy ? null : onRestore,
                  child: const Text('Restore'),
                )
              else
                TextButton(
                  onPressed: busy ? null : onComplete,
                  child: Text(completed ? 'Reopen' : 'Mark complete'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

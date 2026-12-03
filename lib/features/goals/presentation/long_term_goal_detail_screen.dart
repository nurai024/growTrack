import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/goal_progress.dart';
import '../../../shared/widgets/app_dialogs.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/long_term_goal_providers.dart';

class LongTermGoalDetailScreen extends ConsumerWidget {
  const LongTermGoalDetailScreen({required this.goalId, super.key});

  final int goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalAsync = ref.watch(goalDetailProvider(goalId));
    final milestones =
        ref.watch(goalMilestonesProvider(goalId)).value ?? const [];
    final summary = ref
        .watch(goalSummariesProvider)
        .value
        ?.where((item) => item.goal.id == goalId)
        .firstOrNull;
    final action = ref.watch(goalActionProvider);

    ref.listen(goalActionProvider, (previous, next) {
      final message = next.error ?? next.message;
      if (message == null || message == previous?.message) return;
      showAppSnackBar(context, message, isError: next.error != null);
      ref.read(goalActionProvider.notifier).clearFeedback();
    });

    return goalAsync.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (error, _) => Scaffold(
        body: ErrorView(
          message: 'Could not load this goal.',
          onRetry: () => ref.invalidate(goalDetailProvider(goalId)),
        ),
      ),
      data: (goal) {
        if (goal == null) {
          return const Scaffold(
            body: EmptyView(
              title: 'Goal not found',
              message: 'It may have been deleted.',
            ),
          );
        }
        final progress =
            summary?.progress ??
            GoalProgressCalculator.compute(
              source: goal.progressSource,
              manualProgress: goal.manualProgress,
              targetValue: goal.targetValue,
              milestoneCompletion: [
                for (final milestone in milestones) milestone.isCompleted,
              ],
              trackedValue: 0,
            );
        return _Body(
          goal: goal,
          milestones: milestones,
          progress: progress,
          busy: action.busy,
        );
      },
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.goal,
    required this.milestones,
    required this.progress,
    required this.busy,
  });

  final LongTermGoal goal;
  final List<Milestone> milestones;
  final GoalProgressInfo progress;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final completed = goal.completedAt != null;
    final archived = goal.archivedAt != null;
    final manual = goal.progressSource == GoalProgressSource.manual;

    return AppPage(
      title: goal.title,
      subtitle: goal.category.label,
      onBack: () => Navigator.of(context).maybePop(),
      actions: [
        IconButton(
          tooltip: 'Edit goal',
          onPressed: () =>
              AppNavigation.push(context, Routes.goalEdit(goal.id)),
          icon: const Icon(Icons.edit_outlined),
        ),
        PopupMenuButton<String>(
          tooltip: 'Goal actions',
          onSelected: (value) => _onMenu(context, ref, value),
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'archive',
              child: Text(archived ? 'Restore from archive' : 'Archive'),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Text(
                'Delete',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          ],
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          if (archived)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
              child: PillLabel(
                label: 'Archived goal',
                icon: Icons.inventory_2_outlined,
                color: AppPalette.cyan,
              ),
            ),
          if (completed)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: PillLabel(
                label:
                    'Completed ${Formatters.dayMonthYear(goal.completedAt!)}',
                icon: Icons.verified_rounded,
                color: context.gtColors.success,
              ),
            ),
          GlassCard(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppPalette.purple.withValues(alpha: 0.2),
                theme.colorScheme.surfaceContainer.withValues(alpha: 0.9),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Progress',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    Text(
                      Formatters.percent(progress.percent),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  child: LinearProgressIndicator(
                    value: progress.ratio,
                    minHeight: 10,
                    color: completed ? context.gtColors.success : null,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  progress.progressLabel(goal.unit),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _sourceDescription(goal),
                  style: theme.textTheme.bodySmall,
                ),
                if (goal.deadline != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Icon(
                        Icons.event_outlined,
                        size: 16,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Deadline ${Formatters.dayMonthYear(goal.deadline!)} · '
                        '${AppDate.relativeLabel(goal.deadline!)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
                if (manual) ...[
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => _addProgress(context, ref, 1),
                        child: const Text('+1'),
                      ),
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => _addProgress(context, ref, 5),
                        child: const Text('+5'),
                      ),
                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () => _setProgress(context, ref),
                        icon: const Icon(Icons.edit_rounded, size: 16),
                        label: const Text('Set progress'),
                      ),
                    ],
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      'Tracked automatically. Manual edits are disabled so this '
                      'source can never be double-counted.',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          GradientButton(
            label: completed ? 'Reopen goal' : 'Mark goal complete',
            icon: completed
                ? Icons.refresh_rounded
                : Icons.check_circle_outline_rounded,
            onPressed: busy
                ? null
                : () => ref
                      .read(goalActionProvider.notifier)
                      .setCompleted(goal.id, !completed),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(
            'Milestones',
            actionLabel: 'Add',
            onAction: busy ? null : () => _addMilestone(context, ref),
          ),
          if (milestones.isEmpty)
            const EmptyView(
              icon: Icons.flag_outlined,
              title: 'No milestones yet',
              message: 'Break the goal into checkpoints you can tick off.',
            )
          else
            for (final milestone in milestones)
              _MilestoneTile(
                milestone: milestone,
                busy: busy,
                onToggle: () => ref
                    .read(goalActionProvider.notifier)
                    .toggleMilestone(milestone.id, !milestone.isCompleted),
                onRename: () => _renameMilestone(context, ref, milestone),
                onDelete: () => ref
                    .read(goalActionProvider.notifier)
                    .deleteMilestone(milestone.id),
              ),
          if (goal.description.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('Notes', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            GlassCard(child: Text(goal.description)),
          ],
          const SizedBox(height: AppSpacing.md),
          Text(
            'Completed goals stay in history. Archiving hides a goal without '
            'deleting its milestones or tracked progress.',
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }

  Future<void> _addProgress(
    BuildContext context,
    WidgetRef ref,
    double delta,
  ) async {
    final next = ((goal.manualProgress + delta) * 10).round() / 10;
    await ref
        .read(goalActionProvider.notifier)
        .setManualProgress(goal.id, next);
  }

  Future<void> _setProgress(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(
      text: _format(goal.manualProgress),
    );
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set progress'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Progress',
            suffixText: goal.unit.isEmpty ? null : goal.unit,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              double.tryParse(controller.text.replaceAll(',', '.')),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;
    await ref
        .read(goalActionProvider.notifier)
        .setManualProgress(goal.id, value);
  }

  Future<void> _addMilestone(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New milestone'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 160,
          decoration: const InputDecoration(
            hintText: 'e.g. Finish the first draft',
            counterText: '',
          ),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.trim().isEmpty) return;
    await ref
        .read(goalActionProvider.notifier)
        .addMilestone(goalId: goal.id, title: title);
  }

  Future<void> _renameMilestone(
    BuildContext context,
    WidgetRef ref,
    Milestone milestone,
  ) async {
    final controller = TextEditingController(text: milestone.title);
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename milestone'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 160,
          decoration: const InputDecoration(counterText: ''),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.trim().isEmpty) return;
    await ref
        .read(goalActionProvider.notifier)
        .renameMilestone(milestone.id, title);
  }

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    String value,
  ) async {
    if (value == 'archive') {
      await ref
          .read(goalActionProvider.notifier)
          .setArchived(goal.id, goal.archivedAt == null);
      if (context.mounted) Navigator.of(context).pop();
      return;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this goal?',
      message:
          'Its milestones and progress history will be deleted permanently. '
          'Archive instead if you want to keep the record.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(goalActionProvider.notifier).delete(goal.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  static String _sourceDescription(
    LongTermGoal goal,
  ) => switch (goal.progressSource) {
    GoalProgressSource.manual => 'Progress is entered manually.',
    GoalProgressSource.completedTasks =>
      'Progress counts tasks completed since this goal was created.',
    GoalProgressSource.habit =>
      'Progress counts check-ins of the linked habit after this goal started.',
    GoalProgressSource.focusMinutes =>
      'Progress counts focus minutes completed since this goal was created.',
  };

  static String _format(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
}

class _MilestoneTile extends StatelessWidget {
  const _MilestoneTile({
    required this.milestone,
    required this.busy,
    required this.onToggle,
    required this.onRename,
    required this.onDelete,
  });

  final Milestone milestone;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Checkbox(
            value: milestone.isCompleted,
            onChanged: busy ? null : (_) => onToggle(),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  milestone.title,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    decoration: milestone.isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                if (milestone.dueDate != null)
                  Text(
                    'Due ${Formatters.dayMonthYear(milestone.dueDate!)}',
                    style: theme.textTheme.labelSmall,
                  ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Milestone actions',
            onSelected: (value) => value == 'rename' ? onRename() : onDelete(),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
    );
  }
}

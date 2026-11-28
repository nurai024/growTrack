import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/clock_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/goal_repository.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/goal_providers.dart';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final today = ref.watch(todayProvider);
    final goals = ref.watch(goalsForDayProvider(today));
    final action = ref.watch(goalsControllerProvider);

    ref.listen(goalsControllerProvider, (previous, next) {
      final message = next.error ?? next.message;
      if (message == null || message == previous?.message) return;
      showAppSnackBar(context, message, isError: next.error != null);
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily goals'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: GrowBackground(
        child: SafeArea(
          top: false,
          child: AsyncStateView<List<GoalWithProgress>>(
            value: goals,
            loadingLabel: 'Loading today\'s goals',
            onRetry: () => ref.invalidate(goalsForDayProvider(today)),
            isEmpty: (data) => data.isEmpty,
            emptyBuilder: (context) => EmptyView(
              icon: Icons.flag_rounded,
              title: 'No goals for today',
              message:
                  'Set targets for study, workout, reading and personal time, '
                  'then log progress against them.',
              actionLabel: 'Set up today\'s goals',
              onAction: () => ref
                  .read(goalsControllerProvider.notifier)
                  .ensureDefaults(today, const []),
            ),
            builder: (data) => ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                Text(
                  Formatters.fullDate(today),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                _OverallCard(goals: data),
                const SizedBox(height: AppSpacing.lg),
                SectionHeader(
                  'Targets',
                  actionLabel: 'Reset targets?',
                  onAction: () => _showResetInfo(context),
                ),
                for (final goal in data)
                  _GoalCard(
                    goal: goal,
                    busy: action.busy,
                    onAdd: (hours) => ref
                        .read(goalsControllerProvider.notifier)
                        .logProgress(goal: goal, hours: hours),
                    onEditTarget: () => _editTarget(context, ref, goal),
                    onLogCustom: () => _logCustom(context, ref, goal),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showResetInfo(BuildContext context) {
    showAppSnackBar(
      context,
      'Tap a target value to change it. Progress stacks through the day.',
    );
  }

  Future<void> _editTarget(
    BuildContext context,
    WidgetRef ref,
    GoalWithProgress goal,
  ) async {
    final controller = TextEditingController(
      text: Formatters.hours(goal.goal.targetHours),
    );
    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${goal.goal.type.label} target'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Hours per day',
            suffixText: 'h',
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
    if (result == null) return;
    await ref
        .read(goalsControllerProvider.notifier)
        .setTarget(day: AppDate.today(), type: goal.goal.type, hours: result);
  }

  Future<void> _logCustom(
    BuildContext context,
    WidgetRef ref,
    GoalWithProgress goal,
  ) async {
    final controller = TextEditingController();
    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Log ${goal.goal.type.label.toLowerCase()} hours'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Hours to add',
            hintText: '0.5',
            suffixText: 'h',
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
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;
    await ref
        .read(goalsControllerProvider.notifier)
        .logProgress(goal: goal, hours: result);
  }
}

class _OverallCard extends StatelessWidget {
  const _OverallCard({required this.goals});

  final List<GoalWithProgress> goals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = goals.fold<double>(0, (sum, goal) => sum + goal.ratio);
    final overall = goals.isEmpty ? 0.0 : total / goals.length;
    final completed = goals.where((goal) => goal.ratio >= 1).length;

    return GlassCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppPalette.purple.withValues(alpha: 0.24),
          theme.colorScheme.surfaceContainer.withValues(alpha: 0.9),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Today overall', style: theme.textTheme.bodySmall),
              const Spacer(),
              PillLabel(
                label: '$completed/${goals.length} complete',
                color: completed == goals.length
                    ? context.gtColors.success
                    : theme.colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${(overall * 100).round()}%',
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: overall),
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

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.busy,
    required this.onAdd,
    required this.onEditTarget,
    required this.onLogCustom,
  });

  final GoalWithProgress goal;
  final bool busy;
  final ValueChanged<double> onAdd;
  final VoidCallback onEditTarget;
  final VoidCallback onLogCustom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = goal.ratio >= 1;

    return GlassCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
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
                  goal.goal.type.icon,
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
                      goal.goal.type.label,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      '${Formatters.hoursShort(goal.achievedHours)} of '
                      '${Formatters.hoursShort(goal.goal.targetHours)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (done)
                Icon(Icons.verified_rounded, color: context.gtColors.success),
              TextButton(
                onPressed: onEditTarget,
                child: Text(Formatters.percent(goal.percent)),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: goal.ratio),
              duration: const Duration(milliseconds: 600),
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 8,
                color: done ? context.gtColors.success : null,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _QuickAdd(label: '+15m', onTap: busy ? null : () => onAdd(0.25)),
              const SizedBox(width: AppSpacing.sm),
              _QuickAdd(label: '+30m', onTap: busy ? null : () => onAdd(0.5)),
              const SizedBox(width: AppSpacing.sm),
              _QuickAdd(label: '+1h', onTap: busy ? null : () => onAdd(1)),
              const Spacer(),
              TextButton.icon(
                onPressed: busy ? null : onLogCustom,
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Custom'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAdd extends StatelessWidget {
  const _QuickAdd({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 36),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      ),
      child: Text(label),
    );
  }
}

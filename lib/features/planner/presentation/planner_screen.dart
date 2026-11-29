import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/navigation/app_navigation.dart';

import '../../../core/constants/enums.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/minute_time.dart';
import '../../../data/database/app_database.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../tasks/application/task_providers.dart';
import '../application/planner_providers.dart';
import 'widgets/block_editor_sheet.dart';
import 'widgets/day_timeline.dart';

/// Daily planner: a visual timeline, one-tap scheduling for open tasks and
/// overlap-safe block editing.
class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final day = ref.watch(plannerDayProvider);
    final blocks = ref.watch(plannerBlocksProvider(day));
    final tasks = ref.watch(openTasksProvider);
    final dayController = ref.read(plannerDayProvider.notifier);

    // Materialise scheduled recurrences so future work is visible here too.
    ref.watch(taskRecurrenceSweepProvider);

    return AppPage(
      title: 'Planner',
      subtitle: 'A realistic plan beats a long list',
      onBack: () => context.pop(),
      actions: [
        IconButton(
          tooltip: 'Jump to today',
          onPressed: dayController.jumpToToday,
          icon: const Icon(Icons.today_rounded),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addBlock(context, ref, day),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add block'),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xxxl,
        ),
        children: [
          _DayNavigator(
            day: day,
            onPrevious: () => dayController.shift(-1),
            onNext: () => dayController.shift(1),
            onToday: dayController.jumpToToday,
          ),
          const SizedBox(height: AppSpacing.md),
          blocks.when(
            loading: () => const LoadingView(label: 'Loading your day'),
            error: (error, _) => ErrorView(
              message: 'Could not load this day.',
              onRetry: () => ref.invalidate(plannerBlocksProvider(day)),
            ),
            data: (data) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DaySummary(blocks: data),
                const SizedBox(height: AppSpacing.md),
                DayTimeline(
                  day: day,
                  blocks: data,
                  onBlockTap: (block) =>
                      showBlockEditor(context, day: day, block: block),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            'Schedule a task',
            actionLabel: 'All tasks',
            onAction: () => AppNavigation.go(context, Routes.tasks),
          ),
          tasks.when(
            loading: () => const LoadingView(),
            error: (error, _) => ErrorView(
              message: 'Could not load your tasks.',
              onRetry: () => ref.invalidate(openTasksProvider),
            ),
            data: (data) {
              final open = data.take(6).toList();
              if (open.isEmpty) {
                return const EmptyView(
                  icon: Icons.task_alt_rounded,
                  title: 'No open tasks',
                  message:
                      'Add a task and it will appear here, ready to be '
                      'scheduled into your day.',
                );
              }
              return Column(
                children: [
                  for (final task in open)
                    _UnscheduledTask(
                      task: task,
                      busy: ref.watch(plannerControllerProvider).busy,
                      onSchedule: () => _scheduleTask(context, ref, task, day),
                      onOpen: () => AppNavigation.push(
                        context,
                        Routes.taskDetail(task.id),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Notifications for planned blocks are configured here. Delivery '
            'is completed in the notification stage so permissions and time '
            'zone changes are handled in one place.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Future<void> _addBlock(
    BuildContext context,
    WidgetRef ref,
    DateTime day,
  ) async {
    final start = await ref
        .read(plannerControllerProvider.notifier)
        .suggestedStart(day: day, durationMinutes: 30);
    if (!context.mounted) return;
    await showBlockEditor(context, day: day, startMinute: start ?? 9 * 60);
  }

  Future<void> _scheduleTask(
    BuildContext context,
    WidgetRef ref,
    Task task,
    DateTime day,
  ) async {
    final controller = ref.read(plannerControllerProvider.notifier);
    final saved = await controller.scheduleTask(task, day);
    if (!context.mounted) return;
    if (saved) {
      final blocks = await ref
          .read(plannerControllerProvider.notifier)
          .blocksOf(day);
      if (!context.mounted) return;
      final match = blocks.where((block) => block.taskId == task.id).toList();
      showAppSnackBar(
        context,
        match.isEmpty
            ? 'Task scheduled'
            : 'Scheduled at ${MinuteTime.formatRange(match.last.startMinute, match.last.endMinute)}',
      );
    } else {
      showAppSnackBar(
        context,
        ref.read(plannerControllerProvider).error ??
            'Could not schedule that task.',
        isError: true,
      );
    }
  }
}

class _DayNavigator extends StatelessWidget {
  const _DayNavigator({
    required this.day,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  final DateTime day;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isToday = AppDate.isSameDay(day, DateTime.now());
    return GlassCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous day',
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  isToday ? 'Today' : Formatters.weekday(day),
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  Formatters.fullDate(day),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          _todayButton(isToday, onToday),
          IconButton(
            tooltip: 'Next day',
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }

  Widget _todayButton(bool isToday, VoidCallback onToday) {
    if (isToday) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Back to today',
      onPressed: onToday,
      icon: const Icon(Icons.today_rounded),
    );
  }
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({required this.blocks});

  final List<ScheduleBlock> blocks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plannedMinutes = blocks.fold<int>(
      0,
      (sum, block) => sum + block.endMinute - block.startMinute,
    );
    final focusMinutes = blocks
        .where((block) => block.kind == ScheduleKind.focus)
        .fold<int>(
          0,
          (sum, block) => sum + block.endMinute - block.startMinute,
        );

    return GlassCard(
      child: Row(
        children: [
          Expanded(
            child: StatTile(
              label: 'Blocks',
              value: '${blocks.length}',
              icon: Icons.view_timeline_outlined,
            ),
          ),
          Expanded(
            child: StatTile(
              label: 'Planned',
              value: _durationLabel(plannedMinutes),
              icon: Icons.schedule_rounded,
              accent: theme.colorScheme.secondary,
            ),
          ),
          Expanded(
            child: StatTile(
              label: 'Focus time',
              value: _durationLabel(focusMinutes),
              icon: Icons.center_focus_strong_rounded,
              accent: Theme.of(context).colorScheme.tertiary,
            ),
          ),
        ],
      ),
    );
  }

  static String _durationLabel(int minutes) {
    if (minutes == 0) return '0m';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours == 0) return '${rest}m';
    if (rest == 0) return '${hours}h';
    return '${hours}h ${rest}m';
  }
}

class _UnscheduledTask extends StatelessWidget {
  const _UnscheduledTask({
    required this.task,
    required this.busy,
    required this.onSchedule,
    required this.onOpen,
  });

  final Task task;
  final bool busy;
  final VoidCallback onSchedule;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      onTap: onOpen,
      child: Row(
        children: [
          Icon(task.category.icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  '${task.estimatedMinutes ?? 30} min estimated',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: busy ? null : onSchedule,
            child: const Text('Schedule'),
          ),
        ],
      ),
    );
  }
}

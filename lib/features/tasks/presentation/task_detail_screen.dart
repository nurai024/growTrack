import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/task_providers.dart';

class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({required this.taskId, super.key});

  final int? taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = taskId;
    if (id == null) {
      return const Scaffold(
        body: EmptyView(
          title: 'Invalid task',
          message: 'The task id in this link is not valid.',
        ),
      );
    }

    final task = ref.watch(taskDetailProvider(id));

    return Scaffold(
      body: GrowBackground(
        child: SafeArea(
          child: Column(
            children: [
              _DetailAppBar(taskId: id),
              Expanded(
                child: AsyncStateView<Task?>(
                  value: task,
                  onRetry: () => ref.invalidate(taskDetailProvider(id)),
                  isEmpty: (data) => data == null,
                  emptyBuilder: (context) => const EmptyView(
                    icon: Icons.search_off_rounded,
                    title: 'Task not found',
                    message: 'It may have been deleted on another screen.',
                  ),
                  builder: (data) => _TaskDetailBody(task: data!),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailAppBar extends ConsumerWidget {
  const _DetailAppBar({required this.taskId});

  final int taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => context.pop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Edit task',
            onPressed: () => context.push(Routes.taskEdit(taskId)),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Delete task',
            onPressed: () => _confirmDelete(context, ref),
            icon: Icon(
              Icons.delete_outline_rounded,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this task?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(taskRepositoryProvider).deleteTask(taskId);
      if (context.mounted) context.pop();
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, messageFor(error), isError: true);
      }
    }
  }
}

class _TaskDetailBody extends ConsumerWidget {
  const _TaskDetailBody({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.gtColors;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        Text(
          task.title,
          style: theme.textTheme.headlineMedium?.copyWith(
            decoration: task.isCompleted ? TextDecoration.lineThrough : null,
            color: task.isCompleted
                ? theme.colorScheme.onSurfaceVariant
                : theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            PillLabel(
              label: task.category.label,
              icon: task.category.icon,
              color: theme.colorScheme.secondary,
            ),
            PillLabel(
              label: '${task.priority.label} priority',
              color: switch (task.priority) {
                TaskPriority.low => colors.success,
                TaskPriority.medium => colors.warning,
                TaskPriority.high => colors.danger,
              },
            ),
            PillLabel(
              label: task.isCompleted ? 'Completed' : 'Open',
              icon: task.isCompleted
                  ? Icons.check_circle_outline_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: task.isCompleted
                  ? colors.success
                  : theme.colorScheme.primary,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        GlassCard(
          child: Column(
            children: [
              _MetaRow(
                icon: Icons.event_outlined,
                label: 'Due',
                value: task.dueDate == null
                    ? 'No deadline'
                    : Formatters.fullDate(task.dueDate!),
              ),
              const Divider(height: AppSpacing.xl),
              _MetaRow(
                icon: Icons.add_circle_outline_rounded,
                label: 'Created',
                value: Formatters.dayMonthYear(task.createdAt),
              ),
              if (task.completedAt != null) ...[
                const Divider(height: AppSpacing.xl),
                _MetaRow(
                  icon: Icons.task_alt_rounded,
                  label: 'Completed',
                  value: Formatters.dayMonthYear(task.completedAt!),
                ),
              ],
            ],
          ),
        ),
        if (task.notes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          SectionHeader('Notes'),
          GlassCard(
            child: Text(
              task.notes,
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        GradientButton(
          label: task.isCompleted ? 'Mark as open' : 'Mark as complete',
          icon: task.isCompleted
              ? Icons.undo_rounded
              : Icons.check_rounded,
          onPressed: () async {
            try {
              await ref
                  .read(taskRepositoryProvider)
                  .toggleCompleted(task.id, !task.isCompleted);
            } catch (error) {
              if (context.mounted) {
                showAppSnackBar(context, messageFor(error), isError: true);
              }
            }
          },
        ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.md),
        Text(label, style: theme.textTheme.bodyMedium),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

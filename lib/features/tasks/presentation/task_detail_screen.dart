import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/navigation/app_navigation.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/minute_time.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../domain/recurrence.dart';
import '../../../shared/widgets/app_dialogs.dart';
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
                    message:
                        'It may have been deleted. Recently Deleted will be '
                        'available in Settings.',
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
            onPressed: () =>
                AppNavigation.push(context, Routes.taskEdit(taskId)),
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
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this task?',
      message:
          'It will be hidden from lists and analytics. You can undo this now, '
          'and restore it later from Recently Deleted.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(taskRepositoryProvider).deleteTask(taskId);
      if (context.mounted) context.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Task moved to Recently Deleted'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () =>
                  ref.read(taskRepositoryProvider).restoreTask(taskId),
            ),
          ),
        );
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, messageFor(error), isError: true);
      }
    }
  }
}

class _TaskDetailBody extends ConsumerStatefulWidget {
  const _TaskDetailBody({required this.task});

  final Task task;

  @override
  ConsumerState<_TaskDetailBody> createState() => _TaskDetailBodyState();
}

class _TaskDetailBodyState extends ConsumerState<_TaskDetailBody> {
  final TextEditingController _newSubtask = TextEditingController();
  bool _addingSubtask = false;

  @override
  void dispose() {
    _newSubtask.dispose();
    super.dispose();
  }

  Future<void> _addSubtask() async {
    final title = _newSubtask.text.trim();
    if (title.isEmpty || _addingSubtask) return;
    setState(() => _addingSubtask = true);
    try {
      await ref
          .read(taskRepositoryProvider)
          .addSubtask(parentId: widget.task.id, title: title);
      _newSubtask.clear();
      if (mounted) FocusScope.of(context).unfocus();
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, messageFor(error), isError: true);
      }
    } finally {
      if (mounted) setState(() => _addingSubtask = false);
    }
  }

  Future<void> _moveSubtask(List<Task> tasks, int index, int delta) async {
    final target = index + delta;
    if (target < 0 || target >= tasks.length) return;
    final ids = tasks.map((task) => task.id).toList();
    final moved = ids.removeAt(index);
    ids.insert(target, moved);
    try {
      await ref
          .read(taskRepositoryProvider)
          .reorderSubtasks(widget.task.id, ids);
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, messageFor(error), isError: true);
      }
    }
  }

  Future<void> _renameSubtask(Task subtask) async {
    final value = await showDialog<String>(
      context: context,
      builder: (context) => _RenameSubtaskDialog(initial: subtask.title),
    );
    if (value == null || !mounted) return;
    try {
      await ref.read(taskRepositoryProvider).renameSubtask(subtask.id, value);
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, messageFor(error), isError: true);
      }
    }
  }

  Future<void> _deleteSubtask(Task subtask) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this subtask?',
      message: 'Only this subtask is removed from the checklist.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(taskRepositoryProvider).deleteSubtask(subtask.id);
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, messageFor(error), isError: true);
      }
    }
  }

  Future<void> _skipOccurrence() async {
    final task = widget.task;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(taskRepositoryProvider).skipOccurrence(task.id);
      if (!mounted) return;
      context.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Occurrence skipped')),
      );
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, messageFor(error), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final task = widget.task;
    final subtasks = ref.watch(subtasksProvider(task.id));
    final rule = RecurrenceRule.fromColumns(
      kind: task.recurrenceKind,
      interval: task.recurrenceInterval,
      weekdays: task.recurrenceWeekdays,
      endDate: task.recurrenceEndDate,
      mode: task.recurrenceMode,
    );
    final isOccurrence = task.recurrenceSourceId != null;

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
            if (rule.isRecurring)
              PillLabel(
                label: rule.description,
                icon: Icons.event_repeat_rounded,
                color: AppPalette.cyan,
              ),
            if (isOccurrence)
              PillLabel(
                label: task.isRecurrenceOverride
                    ? 'Edited occurrence'
                    : 'Occurrence',
                icon: Icons.content_copy_rounded,
                color: theme.colorScheme.onSurfaceVariant,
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
              if (task.estimatedMinutes != null) ...[
                const Divider(height: AppSpacing.xl),
                _MetaRow(
                  icon: Icons.hourglass_bottom_rounded,
                  label: 'Estimated',
                  value: '${task.estimatedMinutes} min',
                ),
              ],
              if (task.dueDate != null) ...[
                const Divider(height: AppSpacing.xl),
                _MetaRow(
                  icon: Icons.notifications_none_rounded,
                  label: 'Reminder',
                  value: task.reminderMinutes >= 0
                      ? MinuteTime.format(task.reminderMinutes)
                      : 'Off',
                ),
              ],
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
        const SizedBox(height: AppSpacing.xl),
        subtasks.when(
          loading: () => const LoadingView(),
          error: (error, _) => ErrorView(
            message: 'Could not load subtasks.',
            onRetry: () => ref.invalidate(subtasksProvider(task.id)),
          ),
          data: (items) => _SubtaskSection(
            items: items,
            controller: _newSubtask,
            adding: _addingSubtask,
            onAdd: _addSubtask,
            onToggle: (subtask, value) => ref
                .read(taskRepositoryProvider)
                .toggleSubtask(subtask.id, value),
            onRename: _renameSubtask,
            onDelete: _deleteSubtask,
            onMoveUp: (index) => _moveSubtask(items, index, -1),
            onMoveDown: (index) => _moveSubtask(items, index, 1),
          ),
        ),
        if (task.notes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          SectionHeader('Notes'),
          GlassCard(child: Text(task.notes, style: theme.textTheme.bodyLarge)),
        ],
        if (isOccurrence) ...[
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton.icon(
            onPressed: _skipOccurrence,
            icon: const Icon(Icons.skip_next_rounded, size: 18),
            label: const Text('Skip this occurrence'),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        GradientButton(
          label: task.isCompleted ? 'Mark as open' : 'Mark as complete',
          icon: task.isCompleted ? Icons.undo_rounded : Icons.check_rounded,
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

class _SubtaskSection extends StatelessWidget {
  const _SubtaskSection({
    required this.items,
    required this.controller,
    required this.adding,
    required this.onAdd,
    required this.onToggle,
    required this.onRename,
    required this.onDelete,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final List<Task> items;
  final TextEditingController controller;
  final bool adding;
  final VoidCallback onAdd;
  final void Function(Task subtask, bool value) onToggle;
  final ValueChanged<Task> onRename;
  final ValueChanged<Task> onDelete;
  final ValueChanged<int> onMoveUp;
  final ValueChanged<int> onMoveDown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = items.where((task) => task.isCompleted).length;
    final progress = items.isEmpty ? 0.0 : done / items.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Subtasks'),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (items.isEmpty)
                Text(
                  'Break this task into small steps. Subtask progress is shown '
                  'here and does not inflate task statistics.',
                  style: theme.textTheme.bodySmall,
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$done of ${items.length} done',
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                    Text(
                      '${(progress * 100).round()}%',
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  child: LinearProgressIndicator(value: progress, minHeight: 8),
                ),
                const SizedBox(height: AppSpacing.md),
                for (var index = 0; index < items.length; index++)
                  _SubtaskRow(
                    subtask: items[index],
                    isFirst: index == 0,
                    isLast: index == items.length - 1,
                    onToggle: (value) => onToggle(items[index], value),
                    onRename: () => onRename(items[index]),
                    onDelete: () => onDelete(items[index]),
                    onMoveUp: () => onMoveUp(index),
                    onMoveDown: () => onMoveDown(index),
                  ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      textInputAction: TextInputAction.done,
                      maxLength: 160,
                      onSubmitted: (_) => onAdd(),
                      decoration: const InputDecoration(
                        hintText: 'Add a small next step',
                        counterText: '',
                        prefixIcon: Icon(Icons.subdirectory_arrow_right),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  IconButton.filled(
                    tooltip: 'Add subtask',
                    onPressed: adding ? null : onAdd,
                    icon: adding
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SubtaskRow extends StatelessWidget {
  const _SubtaskRow({
    required this.subtask,
    required this.isFirst,
    required this.isLast,
    required this.onToggle,
    required this.onRename,
    required this.onDelete,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final Task subtask;
  final bool isFirst;
  final bool isLast;
  final ValueChanged<bool> onToggle;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Checkbox(
          value: subtask.isCompleted,
          onChanged: (value) => onToggle(value ?? false),
        ),
        Expanded(
          child: InkWell(
            onTap: onRename,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(
                subtask.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  decoration: subtask.isCompleted
                      ? TextDecoration.lineThrough
                      : null,
                  color: subtask.isCompleted
                      ? theme.colorScheme.onSurfaceVariant
                      : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Move subtask up',
          onPressed: isFirst ? null : onMoveUp,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
        ),
        IconButton(
          tooltip: 'Move subtask down',
          onPressed: isLast ? null : onMoveDown,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
        ),
        IconButton(
          tooltip: 'Delete subtask',
          onPressed: onDelete,
          visualDensity: VisualDensity.compact,
          icon: Icon(
            Icons.close_rounded,
            size: 18,
            color: theme.colorScheme.error,
          ),
        ),
      ],
    );
  }
}

class _RenameSubtaskDialog extends StatefulWidget {
  const _RenameSubtaskDialog({required this.initial});

  final String initial;

  @override
  State<_RenameSubtaskDialog> createState() => _RenameSubtaskDialogState();
}

class _RenameSubtaskDialogState extends State<_RenameSubtaskDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename subtask'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 160,
        decoration: const InputDecoration(counterText: ''),
        onSubmitted: (value) => Navigator.pop(context, value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Save'),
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

import 'package:flutter/material.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/database/app_database.dart';
import '../../../../shared/widgets/app_widgets.dart';
import '../../../../shared/widgets/glass_card.dart';

class TaskTile extends StatelessWidget {
  const TaskTile({
    required this.task,
    super.key,
    this.onTap,
    this.onToggle,
    this.onDelete,
    this.busy = false,
  });

  final Task task;
  final VoidCallback? onTap;
  final VoidCallback? onToggle;
  final VoidCallback? onDelete;
  final bool busy;

  Color _priorityColor(BuildContext context) {
    return switch (task.priority) {
      TaskPriority.low => context.gtColors.success,
      TaskPriority.medium => context.gtColors.warning,
      TaskPriority.high => context.gtColors.danger,
    };
  }

  String? get _dueLabel {
    final due = task.dueDate;
    if (due == null) return null;
    final overdue = !task.isCompleted &&
        AppDate.dateOnly(due).isBefore(AppDate.today());
    return overdue
        ? 'Overdue · ${Formatters.dayMonth(due)}'
        : '${AppDate.relativeLabel(due)} · ${Formatters.dayMonth(due)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final priorityColor = _priorityColor(context);
    final overdue = _dueLabel?.startsWith('Overdue') ?? false;

    return Dismissible(
      key: ValueKey('task-${task.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        return await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Delete task?'),
                content: Text(
                  '"${task.title}" will be removed permanently.',
                ),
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
            ) ??
            false;
      },
      onDismissed: (_) => onDelete?.call(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.xl),
        margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: theme.colorScheme.error.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: GlassCard(
        margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
        ),
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label: task.isCompleted
                  ? 'Mark ${task.title} as not done'
                  : 'Mark ${task.title} as done',
              child: Checkbox(
                value: task.isCompleted,
                onChanged: busy ? null : (_) => onToggle?.call(),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 220),
                    style: theme.textTheme.titleMedium!.copyWith(
                      decoration: task.isCompleted
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                      color: task.isCompleted
                          ? theme.colorScheme.onSurfaceVariant
                          : theme.colorScheme.onSurface,
                    ),
                    child: Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (task.notes.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      task.notes,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      PillLabel(
                        label: task.category.label,
                        icon: task.category.icon,
                        color: theme.colorScheme.secondary,
                      ),
                      PillLabel(
                        label: task.priority.label,
                        color: priorityColor,
                        selected: !task.isCompleted,
                      ),
                      if (_dueLabel != null)
                        PillLabel(
                          label: _dueLabel!,
                          icon: overdue
                              ? Icons.warning_amber_rounded
                              : Icons.event_outlined,
                          color: overdue
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (busy)
              const Padding(
                padding: EdgeInsets.only(left: AppSpacing.sm),
                child: SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

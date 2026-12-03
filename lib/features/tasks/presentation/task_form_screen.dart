import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/enums.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/minute_time.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/recurrence.dart';
import '../../../shared/widgets/app_dialogs.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/task_form_controller.dart';
import '../application/task_providers.dart';

class TaskFormScreen extends ConsumerWidget {
  const TaskFormScreen({super.key, this.taskId});

  final int? taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isEditing = taskId != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit task' : 'New task'),
        leading: IconButton(
          tooltip: 'Close',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.close_rounded),
        ),
      ),
      body: GrowBackground(
        child: SafeArea(
          top: false,
          child: isEditing
              ? AsyncStateView<Task?>(
                  value: ref.watch(taskDetailProvider(taskId!)),
                  onRetry: () => ref.invalidate(taskDetailProvider(taskId!)),
                  isEmpty: (task) => task == null,
                  emptyBuilder: (context) => const EmptyView(
                    title: 'Task not found',
                    message: 'It may have been deleted.',
                  ),
                  builder: (task) => _TaskForm(
                    key: ValueKey('edit-$taskId'),
                    task: task!,
                    taskId: taskId,
                  ),
                )
              : const _TaskForm(key: ValueKey('new-task')),
        ),
      ),
    );
  }
}

class _TaskForm extends ConsumerStatefulWidget {
  const _TaskForm({this.task, super.key, this.taskId});

  final Task? task;
  final int? taskId;

  @override
  ConsumerState<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends ConsumerState<_TaskForm> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(taskFormControllerProvider.notifier)
          .initialiseFor(widget.task, taskId: widget.taskId);
    });
  }

  Future<void> _pickDate() async {
    final state = ref.read(taskFormControllerProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: state.dueDate ?? AppDate.today(),
      firstDate: DateTime(2020),
      lastDate: AppDate.addDays(AppDate.today(), 365 * 5),
      helpText: 'Choose a deadline',
    );
    if (picked == null) return;
    ref.read(taskFormControllerProvider.notifier).setDueDate(picked);
  }

  Future<void> _pickRecurrenceEnd(TaskFormState state) async {
    final picked = await showDatePicker(
      context: context,
      initialDate:
          state.recurrenceEndDate ?? AppDate.addDays(AppDate.today(), 30),
      firstDate: state.dueDate ?? AppDate.today(),
      lastDate: AppDate.addDays(AppDate.today(), 365 * 5),
      helpText: 'Repeat until',
    );
    if (picked == null) return;
    ref.read(taskFormControllerProvider.notifier).setRecurrenceEndDate(picked);
  }

  Future<void> _pickReminder() async {
    final state = ref.read(taskFormControllerProvider);
    final current = state.reminderMinutes ?? 9 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: 'Remind me at',
    );
    if (picked == null) return;
    ref
        .read(taskFormControllerProvider.notifier)
        .setReminderMinutes(picked.hour * 60 + picked.minute);
  }

  Future<void> _save() async {
    final form = ref.read(taskFormControllerProvider);
    var applyToSeries = true;

    final existing = widget.task;
    final existingRecurring =
        existing != null &&
        (existing.recurrenceKind != RecurrenceKind.none ||
            existing.recurrenceSourceId != null);

    if (widget.taskId != null && existingRecurring) {
      final choice = await showChoiceDialog<bool>(
        context,
        title: 'Which occurrences should change?',
        message:
            'This task repeats. Choose whether to edit only this occurrence or '
            'rebuild the remaining future ones.',
        options: const [
          AppChoice(
            value: false,
            label: 'This occurrence only',
            description: 'Keeps the rest of the series as it is.',
            icon: Icons.looks_one_outlined,
          ),
          AppChoice(
            value: true,
            label: 'This and future occurrences',
            description:
                'Updates the repeat rule and rebuilds uncompleted future '
                'occurrences. Completed history is kept.',
            icon: Icons.event_repeat_rounded,
          ),
        ],
      );
      if (choice == null || !mounted) return;
      applyToSeries = choice;
    } else if (widget.taskId != null) {
      // Enabling recurrence on an existing task creates a series.
      applyToSeries = form.recurrenceKind != RecurrenceKind.none;
    }

    final saved = await ref
        .read(taskFormControllerProvider.notifier)
        .submit(taskId: widget.taskId, applyToSeries: applyToSeries);
    if (!mounted) return;
    if (saved) {
      showAppSnackBar(
        context,
        widget.taskId == null ? 'Task created' : 'Task updated',
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(taskFormControllerProvider);
    final controller = ref.read(taskFormControllerProvider.notifier);
    final theme = Theme.of(context);

    if (!state.initialised) return const LoadingView();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        Text('What needs doing?', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          initialValue: state.title,
          textInputAction: TextInputAction.next,
          maxLength: 160,
          onChanged: controller.setTitle,
          decoration: const InputDecoration(
            hintText: 'e.g. Finish the Android project report',
            prefixIcon: Icon(Icons.edit_note_rounded),
            counterText: '',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Category', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final category in TaskCategory.values)
              ChoiceChip(
                avatar: Icon(category.icon, size: 16),
                label: Text(category.label),
                selected: state.category == category,
                onSelected: (_) => controller.setCategory(category),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Priority', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        SegmentedButton<TaskPriority>(
          segments: [
            for (final priority in TaskPriority.values)
              ButtonSegment(
                value: priority,
                label: Text(priority.label),
                icon: Icon(priority.icon, size: 16),
              ),
          ],
          selected: {state.priority},
          onSelectionChanged: (selection) =>
              controller.setPriority(selection.first),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Estimated time', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          initialValue: state.estimatedInput,
          keyboardType: TextInputType.number,
          onChanged: controller.setEstimatedInput,
          decoration: const InputDecoration(
            hintText: '30',
            suffixText: 'min',
            prefixIcon: Icon(Icons.hourglass_bottom_rounded),
            helperText: 'Used by the planner to size the time block.',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Deadline', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        GlassCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(Icons.event_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  state.dueDate == null
                      ? 'No deadline'
                      : Formatters.fullDate(state.dueDate!),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              if (state.dueDate != null)
                IconButton(
                  tooltip: 'Clear deadline',
                  onPressed: () => controller.setDueDate(null),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              TextButton(onPressed: _pickDate, child: const Text('Choose')),
            ],
          ),
        ),
        if (state.dueDate != null) ...[
          const SizedBox(height: AppSpacing.sm),
          GlassCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.notifications_none_rounded,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    state.reminderMinutes == null
                        ? 'No reminder for this task'
                        : 'Remind me at '
                              '${MinuteTime.format(state.reminderMinutes!)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                if (state.reminderMinutes != null)
                  IconButton(
                    tooltip: 'Clear reminder',
                    onPressed: () => controller.setReminderMinutes(null),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                TextButton(onPressed: _pickReminder, child: const Text('Set')),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('Notes', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          initialValue: state.notes,
          maxLines: 4,
          minLines: 3,
          onChanged: controller.setNotes,
          decoration: const InputDecoration(
            hintText: 'Optional details, links or a plan',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Repeat', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<RecurrenceKind>(
                initialValue: state.recurrenceKind,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Repeat pattern',
                  prefixIcon: Icon(Icons.event_repeat_rounded),
                ),
                items: [
                  for (final kind in RecurrenceKind.values)
                    DropdownMenuItem(value: kind, child: Text(kind.label)),
                ],
                onChanged: (value) =>
                    value == null ? null : controller.setRecurrenceKind(value),
              ),
              if (state.recurrenceKind != RecurrenceKind.none) ...[
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  initialValue: state.recurrenceIntervalInput,
                  keyboardType: TextInputType.number,
                  onChanged: controller.setRecurrenceInterval,
                  decoration: InputDecoration(
                    labelText: 'Every',
                    suffixText: switch (state.recurrenceKind) {
                      RecurrenceKind.daily => 'days',
                      RecurrenceKind.monthly => 'months',
                      _ => 'weeks',
                    },
                  ),
                ),
                if (state.recurrenceKind == RecurrenceKind.weekly ||
                    state.recurrenceKind == RecurrenceKind.custom) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    state.recurrenceKind == RecurrenceKind.weekly
                        ? 'Weekdays (leave empty to use the deadline weekday)'
                        : 'Weekdays',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      for (var weekday = 1; weekday <= 7; weekday++)
                        FilterChip(
                          label: Text(
                            RecurrenceRule.weekdayLabels[weekday - 1],
                          ),
                          selected: RecurrenceRule.includesWeekday(
                            state.recurrenceWeekdays,
                            weekday,
                          ),
                          onSelected: (_) =>
                              controller.toggleRecurrenceWeekday(weekday),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Text('Create occurrences', style: theme.textTheme.bodySmall),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final mode in RecurrenceMode.values)
                      ChoiceChip(
                        label: Text(mode.label),
                        selected: state.recurrenceMode == mode,
                        onSelected: (_) => controller.setRecurrenceMode(mode),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    const Icon(Icons.event_busy_rounded, size: 18),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        state.recurrenceEndDate == null
                            ? 'No end date'
                            : 'Until ${Formatters.dayMonthYear(state.recurrenceEndDate!)}',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    if (state.recurrenceEndDate != null)
                      IconButton(
                        tooltip: 'Clear end date',
                        onPressed: () => controller.setRecurrenceEndDate(null),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    TextButton(
                      onPressed: () => _pickRecurrenceEnd(state),
                      child: const Text('Choose'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  state.recurrence.description,
                  style: theme.textTheme.labelSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Occurrences are generated up to 60 days ahead, so future '
                  'work is visible even if an earlier one is not completed.',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ],
          ),
        ),
        if (state.error != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            state.error!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        GradientButton(
          label: widget.taskId == null ? 'Create task' : 'Save changes',
          icon: Icons.check_rounded,
          busy: state.isSaving,
          onPressed: state.canSave ? _save : null,
        ),
      ],
    );
  }
}

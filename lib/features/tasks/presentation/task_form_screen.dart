import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/enums.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/database/app_database.dart';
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

  Future<void> _save() async {
    final saved = await ref
        .read(taskFormControllerProvider.notifier)
        .submit(taskId: widget.taskId);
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
        Text('Deadline', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        GlassCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(
                Icons.event_outlined,
                color: theme.colorScheme.primary,
              ),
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
              TextButton(
                onPressed: _pickDate,
                child: const Text('Choose'),
              ),
            ],
          ),
        ),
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

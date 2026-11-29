import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/navigation/app_navigation.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/task_repository.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/task_providers.dart';
import 'widgets/task_tile.dart';

class TaskListScreen extends ConsumerWidget {
  const TaskListScreen({super.key});

  static const Map<TaskFilter, String> _filterLabels = {
    TaskFilter.all: 'All',
    TaskFilter.today: 'Today',
    TaskFilter.upcoming: 'Upcoming',
    TaskFilter.overdue: 'Overdue',
    TaskFilter.completed: 'Done',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(taskListControllerProvider);
    final controller = ref.read(taskListControllerProvider.notifier);
    final query = TaskQuery(filter: state.filter, category: state.category);
    final tasks = ref.watch(taskListProvider(query));
    final openCount = ref.watch(openTaskCountProvider).value ?? 0;
    // Keep recurring occurrences materialised while the list is visible.
    ref.watch(taskRecurrenceSweepProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => AppNavigation.push(context, Routes.taskNew),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New task'),
      ),
      body: GrowBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  0,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tasks',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            openCount == 1
                                ? '1 task still open'
                                : '$openCount tasks still open',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Open planner',
                      onPressed: () =>
                          AppNavigation.push(context, Routes.planner),
                      icon: const Icon(Icons.view_timeline_rounded),
                    ),
                    IconButton(
                      tooltip: 'Productivity tracker',
                      onPressed: () =>
                          AppNavigation.push(context, Routes.productivity),
                      icon: const Icon(Icons.timelapse_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  itemCount: _filterLabels.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final entry = _filterLabels.entries.elementAt(index);
                    return ChoiceChip(
                      label: Text(entry.value),
                      selected: state.filter == entry.key,
                      onSelected: (_) => controller.setFilter(entry.key),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: FilterChip(
                        label: const Text('All categories'),
                        selected: state.category == null,
                        onSelected: (_) => controller.selectCategory(null),
                      ),
                    ),
                    for (final category in TaskCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: FilterChip(
                          avatar: Icon(category.icon, size: 16),
                          label: Text(category.label),
                          selected: state.category == category,
                          onSelected: (selected) => controller.selectCategory(
                            selected ? category : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: AsyncStateView<List<Task>>(
                  value: tasks,
                  onRetry: () => ref.invalidate(taskListProvider(query)),
                  loadingLabel: 'Loading your tasks',
                  isEmpty: (data) => data.isEmpty,
                  emptyBuilder: (context) => EmptyView(
                    icon: Icons.checklist_rounded,
                    title:
                        state.filter == TaskFilter.all && state.category == null
                        ? 'No tasks yet'
                        : 'Nothing matches this filter',
                    message:
                        state.filter == TaskFilter.all && state.category == null
                        ? 'Create your first task and it will appear here, even offline.'
                        : 'Try a different filter or category.',
                    actionLabel: 'Create a task',
                    onAction: () => AppNavigation.push(context, Routes.taskNew),
                  ),
                  builder: (data) => RefreshIndicator(
                    onRefresh: () async =>
                        ref.invalidate(openTaskCountProvider),
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        120,
                      ),
                      itemCount: data.length,
                      // Real lazy list: only visible rows are built.
                      itemBuilder: (context, index) {
                        final task = data[index];
                        return TaskTile(
                          task: task,
                          busy: state.busyTaskId == task.id,
                          onTap: () => AppNavigation.push(
                            context,
                            Routes.taskDetail(task.id),
                          ),
                          onToggle: () =>
                              _guard(context, () => controller.toggle(task)),
                          onDelete: () =>
                              _delete(context, ref, controller, task),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    TaskListController controller,
    Task task,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await controller.deleteTask(task.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Task moved to Recently Deleted'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () =>
                  ref.read(taskRepositoryProvider).restoreTask(task.id),
            ),
          ),
        );
    } catch (error) {
      if (!context.mounted) return;
      showAppSnackBar(context, messageFor(error), isError: true);
    }
  }

  Future<void> _guard(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (!context.mounted) return;
      showAppSnackBar(context, messageFor(error), isError: true);
    }
  }
}

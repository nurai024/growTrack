import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/providers/clock_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/database/app_database.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../domain/habit_stats.dart';
import '../application/habit_providers.dart';

class HabitsScreen extends ConsumerWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(habitCardsProvider);
    final action = ref.watch(habitActionProvider);

    ref.listen(habitActionProvider, (previous, next) {
      final message = next.error ?? next.message;
      if (message == null || message == previous?.message) return;
      showAppSnackBar(context, message, isError: next.error != null);
      ref.read(habitActionProvider.notifier).clearFeedback();
    });

    return AppPage(
      title: 'Habits',
      subtitle: 'Consistency beats intensity',
      onBack: () => Navigator.of(context).maybePop(),
      actions: [
        IconButton(
          tooltip: 'Archived habits',
          onPressed: () => _showArchive(context, ref),
          icon: const Icon(Icons.inventory_2_outlined),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => AppNavigation.push(context, Routes.habitNew),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New habit'),
      ),
      child: AsyncStateView<List<HabitCardData>>(
        value: cards,
        loadingLabel: 'Loading your habits',
        onRetry: () => ref.invalidate(habitLibraryProvider),
        isEmpty: (data) => data.isEmpty,
        emptyBuilder: (context) => EmptyView(
          icon: Icons.repeat_rounded,
          title: 'No habits yet',
          message:
              'Create a daily or weekly habit, choose rest days, and track '
              'honest streaks over time.',
          actionLabel: 'Create a habit',
          onAction: () => AppNavigation.push(context, Routes.habitNew),
        ),
        builder: (data) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xxxl,
          ),
          children: [
            _TodaySummary(cards: data),
            const SizedBox(height: AppSpacing.md),
            for (final card in data)
              _HabitCard(
                card: card,
                busy: action.busy,
                onTap: () => AppNavigation.push(
                  context,
                  Routes.habitDetail(card.habit.id),
                ),
                onToggle: () => ref
                    .read(habitActionProvider.notifier)
                    .toggle(card.habit.id, ref.read(todayProvider)),
                onLog: () => _logValue(context, ref, card),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _logValue(
    BuildContext context,
    WidgetRef ref,
    HabitCardData card,
  ) async {
    final controller = TextEditingController(
      text: card.todayValue == 0 ? '' : _format(card.todayValue),
    );
    final unit = card.habit.unit;
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Log ${card.habit.title}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Amount today',
            suffixText: unit.isEmpty ? null : unit,
            helperText: 'Target: ${_format(card.target)} ${card.habit.unit}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 0.0),
            child: const Text('Clear'),
          ),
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
        .read(habitActionProvider.notifier)
        .logValue(card.habit.id, ref.read(todayProvider), value);
  }

  static String _format(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  Future<void> _showArchive(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _ArchiveSheet(),
    );
  }
}

class _TodaySummary extends StatelessWidget {
  const _TodaySummary({required this.cards});

  final List<HabitCardData> cards;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final due = cards
        .where(
          (card) =>
              card.todayStatus != HabitDayStatus.rest &&
              card.todayStatus != HabitDayStatus.notScheduled,
        )
        .toList();
    final done = due.where((card) => card.doneToday).length;
    final ratio = due.isEmpty ? 0.0 : done / due.length;

    return GlassCard(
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
                  'Today\'s habits',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              PillLabel(
                label: '$done of ${due.length} done',
                color: done == due.length && due.isNotEmpty
                    ? context.gtColors.success
                    : theme.colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            child: LinearProgressIndicator(value: ratio, minHeight: 8),
          ),
          if (due.isEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'No habits are scheduled today. Rest is part of the plan.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _HabitCard extends StatelessWidget {
  const _HabitCard({
    required this.card,
    required this.busy,
    required this.onTap,
    required this.onToggle,
    required this.onLog,
  });

  final HabitCardData card;
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final habit = card.habit;
    final measurable = habit.kind == HabitKind.measurable;
    final today = AppDate.today();
    final weekStart = AppDate.startOfWeek(today);

    return GlassCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: measurable
                ? 'Log ${habit.title}'
                : card.doneToday
                ? 'Mark ${habit.title} as not done'
                : 'Mark ${habit.title} as done',
            child: InkResponse(
              onTap: busy ? null : (measurable ? onLog : onToggle),
              radius: 26,
              child: Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: card.doneToday
                      ? AppPalette.purple.withValues(alpha: 0.25)
                      : theme.colorScheme.surfaceContainerHigh,
                  border: Border.all(
                    color: card.doneToday
                        ? AppPalette.purple
                        : theme.colorScheme.outlineVariant,
                  ),
                ),
                child: measurable
                    ? Text(
                        _format(card.todayValue),
                        style: theme.textTheme.labelMedium,
                      )
                    : Icon(
                        card.doneToday
                            ? Icons.check_rounded
                            : Icons.circle_outlined,
                        size: 22,
                        color: card.doneToday
                            ? AppPalette.purple
                            : theme.colorScheme.onSurfaceVariant,
                      ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(habit.title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  _scheduleLabel(habit),
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (measurable) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${_format(card.todayValue)} of ${_format(card.target)} '
                    '${habit.unit}',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    for (var index = 0; index < 7; index++)
                      _MiniDay(
                        day: weekStart.add(Duration(days: index)),
                        today: today,
                        completed: card.completedDays,
                        rest: card.restDays,
                        weekdays: habit.weekdays,
                        restWeekdays: habit.restWeekdays,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    size: 16,
                    color: colors.warning,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '${card.stats.currentStreak}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.warning,
                    ),
                  ),
                ],
              ),
              Text('day streak', style: theme.textTheme.labelSmall),
            ],
          ),
        ],
      ),
    );
  }

  static String _format(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  static String _scheduleLabel(Habit habit) {
    final base = switch (habit.scheduleKind) {
      HabitScheduleKind.daily => 'Every day',
      HabitScheduleKind.weekly => 'Weekly',
      HabitScheduleKind.custom => 'Custom days',
    };
    final days = _dayList(habit.weekdays);
    final rest = _dayList(habit.restWeekdays);
    final schedule = habit.scheduleKind == HabitScheduleKind.daily
        ? base
        : '$base · $days';
    if (rest.isEmpty) return schedule;
    return '$schedule · rest $rest';
  }

  static String _dayList(int mask) {
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final days = <String>[
      for (var index = 0; index < 7; index++)
        if (mask & (1 << index) != 0) labels[index],
    ];
    return days.isEmpty ? 'None' : days.join(', ');
  }
}

class _MiniDay extends StatelessWidget {
  const _MiniDay({
    required this.day,
    required this.today,
    required this.completed,
    required this.rest,
    required this.weekdays,
    required this.restWeekdays,
  });

  final DateTime day;
  final DateTime today;
  final Set<DateTime> completed;
  final Set<DateTime> rest;
  final int weekdays;
  final int restWeekdays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final bit = 1 << (day.weekday - 1);
    final scheduled = weekdays & bit != 0;
    final isRest = rest.contains(day) || restWeekdays & bit != 0;
    final done = completed.contains(day);
    final isFuture = day.isAfter(today);
    final color = done
        ? AppPalette.purple
        : isRest
        ? AppPalette.cyan.withValues(alpha: 0.6)
        : isFuture || !scheduled
        ? theme.colorScheme.onSurface.withValues(alpha: 0.08)
        : colors.danger.withValues(alpha: 0.35);
    return Semantics(
      label:
          '${_weekday(day)} ${done
              ? 'done'
              : isRest
              ? 'rest'
              : scheduled
              ? 'not done'
              : 'not scheduled'}',
      child: Container(
        width: 20,
        height: 20,
        margin: const EdgeInsets.only(right: 3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color.withValues(alpha: done ? 0.85 : 1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          _weekday(day),
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 9,
            color: done ? Colors.white : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  static String _weekday(DateTime day) =>
      const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][day.weekday - 1];
}

class _ArchiveSheet extends ConsumerWidget {
  const _ArchiveSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final archived = ref.watch(archivedHabitsProvider);
    final deleted = ref.watch(deletedHabitsProvider);
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Archived habits', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Archived habits keep their history and can be restored at any time.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          archived.when(
            loading: () => const LoadingView(),
            error: (error, _) =>
                const EmptyView(title: 'Could not load archived habits'),
            data: (items) => items.isEmpty
                ? const EmptyView(
                    title: 'No archived habits',
                    icon: Icons.inventory_2_outlined,
                  )
                : Column(
                    children: [
                      for (final habit in items)
                        _RestoreRow(
                          habit: habit,
                          archived: true,
                          onRestore: () => ref
                              .read(habitActionProvider.notifier)
                              .archive(habit.id, archived: false),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Recently deleted', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          deleted.when(
            loading: () => const LoadingView(),
            error: (error, _) =>
                const EmptyView(title: 'Could not load deleted habits'),
            data: (items) => items.isEmpty
                ? const EmptyView(
                    title: 'Nothing deleted',
                    icon: Icons.delete_outline_rounded,
                  )
                : Column(
                    children: [
                      for (final habit in items)
                        _RestoreRow(
                          habit: habit,
                          archived: false,
                          onRestore: () => ref
                              .read(habitActionProvider.notifier)
                              .restore(habit.id),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _RestoreRow extends StatelessWidget {
  const _RestoreRow({
    required this.habit,
    required this.archived,
    required this.onRestore,
  });

  final Habit habit;
  final bool archived;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.transparent,
      child: ListTile(
        title: Text(habit.title),
        subtitle: Text(archived ? 'Archived' : 'Deleted'),
        trailing: TextButton(
          onPressed: onRestore,
          child: Text(archived ? 'Restore' : 'Undo delete'),
        ),
      ),
    );
  }
}

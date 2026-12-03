import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/providers/clock_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/database/app_database.dart';
import '../../../shared/widgets/app_dialogs.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../domain/habit_stats.dart';
import '../application/habit_providers.dart';
import 'widgets/habit_heatmap.dart';

class HabitDetailScreen extends ConsumerWidget {
  const HabitDetailScreen({required this.habitId, super.key});

  final int habitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habitAsync = ref.watch(habitDetailProvider(habitId));
    final entries = ref.watch(habitEntriesProvider(habitId)).value ?? const [];
    final skips = ref.watch(habitSkipsProvider(habitId)).value ?? const [];
    final action = ref.watch(habitActionProvider);
    final today = ref.watch(todayProvider);

    ref.listen(habitActionProvider, (previous, next) {
      final message = next.error ?? next.message;
      if (message == null || message == previous?.message) return;
      showAppSnackBar(context, message, isError: next.error != null);
      ref.read(habitActionProvider.notifier).clearFeedback();
    });

    return habitAsync.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (error, _) => Scaffold(
        body: ErrorView(
          message: 'Could not load this habit.',
          onRetry: () => ref.invalidate(habitDetailProvider(habitId)),
        ),
      ),
      data: (habit) {
        if (habit == null) {
          return const Scaffold(
            body: EmptyView(
              title: 'Habit not found',
              message: 'It may have been deleted.',
            ),
          );
        }
        return _Body(
          habit: habit,
          entries: entries,
          skips: skips,
          today: today,
          busy: action.busy,
        );
      },
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.habit,
    required this.entries,
    required this.skips,
    required this.today,
    required this.busy,
  });

  final Habit habit;
  final List<HabitEntry> entries;
  final List<HabitSkip> skips;
  final DateTime today;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final target = habit.targetValue <= 0 ? 1.0 : habit.targetValue;
    final completed = <DateTime>{
      for (final entry in entries)
        if (HabitStatsCalculator.isComplete(entry.value, target))
          AppDate.dateOnly(entry.date),
    };
    final partialValues = <DateTime, double>{
      for (final entry in entries)
        if (entry.value > 0 &&
            !HabitStatsCalculator.isComplete(entry.value, target))
          AppDate.dateOnly(entry.date): entry.value,
    };
    final rest = HabitStatsCalculator.datesOf([
      for (final skip in skips) skip.date,
    ]);
    final stats = HabitStatsCalculator.compute(
      completedDays: completed,
      partialDays: partialValues.keys.toSet(),
      restDays: rest,
      weekdays: habit.weekdays,
      restWeekdays: habit.restWeekdays,
      today: today,
      startDate: habit.startDate,
    );
    final todayEntry = entries
        .where((entry) => AppDate.isSameDay(entry.date, today))
        .firstOrNull;
    final todayStatus = HabitStatsCalculator.statusFor(
      day: today,
      today: today,
      weekdays: habit.weekdays,
      restWeekdays: habit.restWeekdays,
      completedDays: completed,
      restDays: rest,
      partialDays: partialValues.keys.toSet(),
    );

    return AppPage(
      title: habit.title,
      subtitle: _scheduleLabel(habit),
      onBack: () => Navigator.of(context).maybePop(),
      actions: [
        IconButton(
          tooltip: 'Edit habit',
          onPressed: () =>
              AppNavigation.push(context, Routes.habitEdit(habit.id)),
          icon: const Icon(Icons.edit_outlined),
        ),
        PopupMenuButton<String>(
          tooltip: 'Habit actions',
          onSelected: (value) => _onMenu(context, ref, value),
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'archive',
              child: Text(habit.archivedAt == null ? 'Archive' : 'Unarchive'),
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
          _TodayCard(
            habit: habit,
            status: todayStatus,
            todayValue: todayEntry?.value ?? 0,
            target: target,
            busy: busy,
            onToggle: () =>
                ref.read(habitActionProvider.notifier).toggle(habit.id, today),
            onLog: () => _log(context, ref, today, todayEntry?.value ?? 0),
            onAdd: (delta) => ref
                .read(habitActionProvider.notifier)
                .addValue(habit.id, today, delta),
            onRest: () =>
                todayStatus == HabitDayStatus.rest && rest.contains(today)
                ? ref
                      .read(habitActionProvider.notifier)
                      .clearRest(habit.id, today)
                : ref
                      .read(habitActionProvider.notifier)
                      .markRest(habit.id, today),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  label: 'Current streak',
                  value: '${stats.currentStreak}',
                  caption: 'days',
                  icon: Icons.local_fire_department_rounded,
                  accent: context.gtColors.warning,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _StatCard(
                  label: 'Longest',
                  value: '${stats.longestStreak}',
                  caption: 'days',
                  icon: Icons.emoji_events_outlined,
                  accent: AppPalette.purple,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  label: 'This week',
                  value: Formatters.percent(stats.weeklyRate * 100),
                  caption: '${stats.completedDays} done',
                  icon: Icons.calendar_view_week_rounded,
                  accent: context.gtColors.success,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _StatCard(
                  label: 'This month',
                  value: Formatters.percent(stats.monthlyRate * 100),
                  caption: '${stats.restDays} rest days',
                  icon: Icons.calendar_month_rounded,
                  accent: AppPalette.cyan,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          HabitHeatmap(
            habit: habit,
            completedDays: completed,
            partialValues: partialValues,
            restDays: rest,
            today: today,
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(
            'Recent days',
            actionLabel: 'Streak recovery',
            onAction: () => showAppSnackBar(
              context,
              'Mark a missed day as rest to forgive it without faking a '
              'completion.',
            ),
          ),
          for (var offset = 0; offset < 14; offset++)
            _DayRow(
              day: today.subtract(Duration(days: offset)),
              today: today,
              habit: habit,
              entries: entries,
              rest: rest,
              target: target,
              onLog: (value) => ref
                  .read(habitActionProvider.notifier)
                  .logValue(
                    habit.id,
                    today.subtract(Duration(days: offset)),
                    value,
                  ),
              onRest: () {
                final day = today.subtract(Duration(days: offset));
                final status = HabitStatsCalculator.statusFor(
                  day: day,
                  today: today,
                  weekdays: habit.weekdays,
                  restWeekdays: habit.restWeekdays,
                  completedDays: completed,
                  restDays: rest,
                  partialDays: partialValues.keys.toSet(),
                );
                if (status == HabitDayStatus.rest) {
                  ref
                      .read(habitActionProvider.notifier)
                      .clearRest(habit.id, day);
                } else {
                  ref
                      .read(habitActionProvider.notifier)
                      .markRest(habit.id, day);
                }
              },
            ),
          if (habit.note.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('Notes', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            GlassCard(child: Text(habit.note)),
          ],
        ],
      ),
    );
  }

  Future<void> _log(
    BuildContext context,
    WidgetRef ref,
    DateTime day,
    double current,
  ) async {
    final controller = TextEditingController(
      text: current <= 0 ? '' : _format(current),
    );
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Log ${Formatters.dayMonth(day)}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: habit.kind == HabitKind.measurable
                ? 'Amount'
                : 'Log a completion',
            suffixText: habit.unit.isEmpty ? null : habit.unit,
            helperText: habit.kind == HabitKind.measurable
                ? 'Target: ${_format(habit.targetValue)} ${habit.unit}'
                : 'Checkbox habits log the target value.',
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
    final resolved = habit.kind == HabitKind.checkbox && value > 0
        ? (habit.targetValue <= 0 ? 1.0 : habit.targetValue)
        : value;
    await ref
        .read(habitActionProvider.notifier)
        .logValue(habit.id, day, resolved);
  }

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    String value,
  ) async {
    if (value == 'archive') {
      await ref
          .read(habitActionProvider.notifier)
          .archive(habit.id, archived: habit.archivedAt == null);
      if (context.mounted) Navigator.of(context).pop();
      return;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this habit?',
      message:
          'Its history is kept so it can be restored from the archive sheet. '
          'Streaks disappear from statistics while it is deleted.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(habitActionProvider.notifier).delete(habit.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  static String _scheduleLabel(Habit habit) {
    if (habit.archivedAt != null) return 'Archived habit';
    final base = switch (habit.scheduleKind) {
      HabitScheduleKind.daily => 'Every day',
      HabitScheduleKind.weekly => 'Weekly',
      HabitScheduleKind.custom => 'Custom schedule',
    };
    return habit.restWeekdays == 0 ? base : '$base · with rest days';
  }

  static String _format(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.habit,
    required this.status,
    required this.todayValue,
    required this.target,
    required this.busy,
    required this.onToggle,
    required this.onLog,
    required this.onAdd,
    required this.onRest,
  });

  final Habit habit;
  final HabitDayStatus status;
  final double todayValue;
  final double target;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onLog;
  final ValueChanged<double> onAdd;
  final VoidCallback onRest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final measurable = habit.kind == HabitKind.measurable;
    final done = status == HabitDayStatus.done;
    final ratio = (todayValue / target).clamp(0, 1).toDouble();
    return GlassCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppPalette.purple.withValues(alpha: done ? 0.28 : 0.16),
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
                  status == HabitDayStatus.rest
                      ? 'Rest day'
                      : done
                      ? 'Done today'
                      : 'Today',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              PillLabel(
                label: _statusLabel(status),
                color: done
                    ? context.gtColors.success
                    : status == HabitDayStatus.rest
                    ? AppPalette.cyan
                    : theme.colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            measurable
                ? '${_format(todayValue)} of ${_format(target)} ${habit.unit}'
                : done
                ? 'Logged for today'
                : 'Not logged yet',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            child: LinearProgressIndicator(value: ratio, minHeight: 8),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (measurable) ...[
                FilledButton.icon(
                  onPressed: busy ? null : () => onAdd(target),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text('Log ${_format(target)} ${habit.unit}'),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : onLog,
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Custom amount'),
                ),
              ] else
                FilledButton.icon(
                  onPressed: busy ? null : onToggle,
                  icon: Icon(
                    done ? Icons.undo_rounded : Icons.check_rounded,
                    size: 18,
                  ),
                  label: Text(done ? 'Undo today' : 'Mark done'),
                ),
              TextButton.icon(
                onPressed: busy ? null : onRest,
                icon: const Icon(Icons.bedtime_outlined, size: 18),
                label: Text(
                  status == HabitDayStatus.rest ? 'Not a rest day' : 'Rest day',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _statusLabel(HabitDayStatus status) => switch (status) {
    HabitDayStatus.done => 'Complete',
    HabitDayStatus.partial => 'Partial',
    HabitDayStatus.missed => 'Missed',
    HabitDayStatus.rest => 'Rest',
    HabitDayStatus.notScheduled => 'Not scheduled',
    HabitDayStatus.upcoming => 'Open',
  };

  static String _format(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: accent),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(label, style: theme.textTheme.bodySmall),
          Text(
            caption,
            style: theme.textTheme.labelSmall?.copyWith(color: accent),
          ),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.day,
    required this.today,
    required this.habit,
    required this.entries,
    required this.rest,
    required this.target,
    required this.onLog,
    required this.onRest,
  });

  final DateTime day;
  final DateTime today;
  final Habit habit;
  final List<HabitEntry> entries;
  final Set<DateTime> rest;
  final double target;
  final ValueChanged<double> onLog;
  final VoidCallback onRest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = entries
        .where((entry) => AppDate.isSameDay(entry.date, day))
        .firstOrNull;
    final completed = <DateTime>{
      if (entry != null && entry.value >= target) AppDate.dateOnly(day),
    };
    final partial = <DateTime>{
      if (entry != null && entry.value > 0 && entry.value < target)
        AppDate.dateOnly(day),
    };
    final status = HabitStatsCalculator.statusFor(
      day: day,
      today: today,
      weekdays: habit.weekdays,
      restWeekdays: habit.restWeekdays,
      completedDays: completed,
      restDays: rest,
      partialDays: partial,
    );
    final actionable =
        status == HabitDayStatus.missed ||
        status == HabitDayStatus.partial ||
        status == HabitDayStatus.done ||
        status == HabitDayStatus.rest;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              child: Text(
                Formatters.weekdayShort(day),
                style: theme.textTheme.labelMedium,
              ),
            ),
            Expanded(
              child: Text(
                Formatters.dayMonth(day),
                style: theme.textTheme.bodySmall,
              ),
            ),
            if (status == HabitDayStatus.done)
              Icon(Icons.check_circle_rounded, color: theme.colorScheme.primary)
            else if (status == HabitDayStatus.partial)
              Text(
                '${_format(entry!.value)}/${_format(target)}',
                style: theme.textTheme.labelSmall,
              )
            else
              Text(
                _label(status),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: status == HabitDayStatus.missed
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            if (actionable) ...[
              IconButton(
                tooltip: 'Log this day',
                onPressed: () => onLog(entry?.value ?? 0),
                icon: const Icon(Icons.add_rounded, size: 18),
              ),
              IconButton(
                tooltip: status == HabitDayStatus.rest
                    ? 'Remove rest day'
                    : 'Mark as rest day',
                onPressed: onRest,
                icon: Icon(
                  status == HabitDayStatus.rest
                      ? Icons.bedtime_rounded
                      : Icons.bedtime_outlined,
                  size: 18,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _label(HabitDayStatus status) => switch (status) {
    HabitDayStatus.missed => 'Missed',
    HabitDayStatus.rest => 'Rest',
    HabitDayStatus.notScheduled => 'Not scheduled',
    HabitDayStatus.upcoming => 'Today',
    HabitDayStatus.done => 'Done',
    HabitDayStatus.partial => 'Partial',
  };

  static String _format(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
}

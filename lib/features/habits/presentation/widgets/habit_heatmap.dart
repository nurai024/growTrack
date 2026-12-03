import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/database/app_database.dart';
import '../../../../domain/habit_stats.dart';
import '../../../../shared/widgets/glass_card.dart';

/// Twelve-week contribution grid. Rest days are drawn distinctly instead of as
/// failures, and every cell has a semantic label for screen readers.
class HabitHeatmap extends StatelessWidget {
  const HabitHeatmap({
    required this.habit,
    required this.completedDays,
    required this.partialValues,
    required this.restDays,
    required this.today,
    super.key,
    this.weeks = 12,
  });

  final Habit habit;
  final Set<DateTime> completedDays;
  final Map<DateTime, double> partialValues;
  final Set<DateTime> restDays;
  final DateTime today;
  final int weeks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final start = AppDate.startOfWeek(today)
        .subtract(Duration(days: (weeks - 1) * 7));
    final scheduled = habit.weekdays;
    final restWeekdays = habit.restWeekdays;
    final target = habit.targetValue <= 0 ? 1.0 : habit.targetValue;

    return GlassCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cell = ((constraints.maxWidth - 34) / weeks - 3).clamp(
            10.0,
            18.0,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Last $weeks weeks',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    Formatters.percent(
                      completedDays.isEmpty
                          ? 0
                          : (completedDays.length /
                                        (completedDays.length +
                                            _missedCount(
                                              start: start,
                                              today: today,
                                              scheduled: scheduled,
                                              restWeekdays: restWeekdays,
                                              target: target,
                                            )))
                                    .clamp(0, 1) *
                                100,
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              for (var weekday = 1; weekday <= 7; weekday++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          _weekdayLabel(weekday),
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                      for (var week = 0; week < weeks; week++)
                        _cell(
                          context,
                          start.add(Duration(days: week * 7 + weekday - 1)),
                          scheduled: scheduled,
                          restWeekdays: restWeekdays,
                          target: target,
                          size: cell,
                          theme: theme,
                          colors: colors,
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: const [
                  _Legend(color: AppPalette.purple, label: 'Done'),
                  _Legend(color: AppPalette.warning, label: 'Partial'),
                  _Legend(color: AppPalette.cyan, label: 'Rest'),
                  _Legend(label: 'Missed'),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    DateTime day, {
    required int scheduled,
    required int restWeekdays,
    required double target,
    required double size,
    required ThemeData theme,
    required GrowTrackColors colors,
  }) {
    final date = AppDate.dateOnly(day);
    final isFuture = date.isAfter(today);
    final bit = 1 << (date.weekday - 1);
    final isRest = restDays.contains(date) || restWeekdays & bit != 0;
    final isScheduled = scheduled & bit != 0;
    final done = completedDays.contains(date);
    final partial = partialValues[date];

    final status = isRest
        ? HabitDayStatus.rest
        : !isScheduled
        ? HabitDayStatus.notScheduled
        : done
        ? HabitDayStatus.done
        : partial != null
        ? HabitDayStatus.partial
        : isFuture
        ? HabitDayStatus.upcoming
        : HabitDayStatus.missed;

    final (color, alpha) = switch (status) {
      HabitDayStatus.done => (AppPalette.purple, 0.95),
      HabitDayStatus.partial => (AppPalette.warning, 0.8),
      HabitDayStatus.rest => (AppPalette.cyan, 0.55),
      HabitDayStatus.missed => (colors.danger, 0.28),
      HabitDayStatus.notScheduled => (theme.colorScheme.onSurface, 0.05),
      HabitDayStatus.upcoming => (theme.colorScheme.onSurface, 0.05),
    };

    final label = switch (status) {
      HabitDayStatus.done => 'completed',
      HabitDayStatus.partial =>
        'partially completed ${partial?.toStringAsFixed(1)} of ${target.toStringAsFixed(1)}',
      HabitDayStatus.rest => 'rest day',
      HabitDayStatus.missed => 'missed',
      HabitDayStatus.notScheduled => 'not scheduled',
      HabitDayStatus.upcoming => 'upcoming',
    };

    return Semantics(
      label: '${Formatters.dayMonthYear(date)}: $label',
      child: Container(
        width: size,
        height: size,
        margin: const EdgeInsets.only(right: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: alpha),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }

  int _missedCount({
    required DateTime start,
    required DateTime today,
    required int scheduled,
    required int restWeekdays,
    required double target,
  }) {
    var missed = 0;
    for (
      var day = start;
      !day.isAfter(today);
      day = day.add(const Duration(days: 1))
    ) {
      final bit = 1 << (day.weekday - 1);
      if (scheduled & bit == 0) continue;
      if (restWeekdays & bit != 0 || restDays.contains(day)) continue;
      if (day == AppDate.dateOnly(today)) continue;
      if (!completedDays.contains(day) && !partialValues.containsKey(day)) {
        missed++;
      }
    }
    return missed;
  }

  static String _weekdayLabel(int weekday) =>
      const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][weekday - 1];
}

class _Legend extends StatelessWidget {
  const _Legend({required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color:
                color?.withValues(alpha: 0.7) ??
                theme.colorScheme.onSurface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: theme.textTheme.labelSmall),
      ],
    );
  }
}

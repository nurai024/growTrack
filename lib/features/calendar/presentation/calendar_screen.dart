import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/calendar_providers.dart';

class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  static const List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final month = ref.watch(calendarControllerProvider);
    final controller = ref.read(calendarControllerProvider.notifier);
    final data = ref.watch(calendarMonthProvider(month));
    final canGoForward = !AppDate.isSameMonth(month, AppDate.today());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: GrowBackground(
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous month',
                      onPressed: controller.previousMonth,
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Text(
                        Formatters.monthYear(month),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next month',
                      onPressed: canGoForward ? controller.nextMonth : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Row(
                  children: [
                    for (final day in _weekdays)
                      Expanded(
                        child: Center(
                          child: Text(
                            day,
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: AsyncStateView<CalendarMonthData>(
                  value: data,
                  loadingLabel: 'Drawing your month',
                  onRetry: () =>
                      ref.invalidate(calendarMonthProvider(month)),
                  builder: (value) => _MonthGrid(data: value),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.data});

  final CalendarMonthData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final firstDay = DateTime(data.month.year, data.month.month, 1);
    final leading = firstDay.weekday - DateTime.monday;
    final days = AppDate.daysInMonth(data.month);
    final tracked = data.days.values.where((day) => day.tracked).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        GlassCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Tracked days',
                  value: '$tracked',
                  icon: Icons.check_circle_outline_rounded,
                ),
              ),
              Expanded(
                child: StatTile(
                  label: 'Journal entries',
                  value:
                      '${data.days.values.where((day) => day.hasJournal).length}',
                  icon: Icons.menu_book_outlined,
                  accent: AppPalette.cyan,
                ),
              ),
              Expanded(
                child: StatTile(
                  label: 'Moods',
                  value:
                      '${data.days.values.where((day) => day.mood != null).length}',
                  icon: Icons.mood_outlined,
                  accent: AppPalette.success,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: AppSpacing.xs,
            crossAxisSpacing: AppSpacing.xs,
            childAspectRatio: 0.72,
          ),
          itemCount: leading + days,
          itemBuilder: (context, index) {
            if (index < leading) return const SizedBox.shrink();
            final date = DateTime(data.month.year, data.month.month, index - leading + 1);
            final day = data.days[date];
            return _DayCell(
              date: date,
              data: day,
              isToday: AppDate.isSameDay(date, AppDate.today()),
              isFuture: date.isAfter(AppDate.today()),
              onTap: day == null
                  ? null
                  : () => _showDayDetails(context, day),
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Icon(
              Icons.touch_app_rounded,
              size: 14,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                'Tap a day to see productivity, tasks, mood and journal.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _showDayDetails(BuildContext context, CalendarDayData day) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _DaySheet(day: day),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.data,
    required this.isToday,
    required this.isFuture,
    this.onTap,
  });

  final DateTime date;
  final CalendarDayData? data;
  final bool isToday;
  final bool isFuture;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final percentage = data?.percentage ?? 0;
    final tracked = data?.tracked ?? false;

    final fill = tracked
        ? Color.lerp(
            theme.colorScheme.surfaceContainerHigh,
            colors.accentGradient.first,
            (percentage / 100).clamp(0.12, 0.75),
          )!
        : theme.colorScheme.surfaceContainerLow;

    return Semantics(
      label: '${Formatters.fullDate(date)}'
          '${tracked ? ', ${percentage.toStringAsFixed(0)} percent' : ''}',
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: isFuture ? Colors.transparent : fill,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: isToday
                ? Border.all(color: theme.colorScheme.primary, width: 1.6)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${date.day}',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                  color: isFuture
                      ? theme.colorScheme.onSurfaceVariant
                          .withValues(alpha: 0.4)
                      : theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              if (data?.mood != null)
                Text(
                  data!.mood!.mood.emoji,
                  style: const TextStyle(fontSize: 10),
                )
              else if (tracked)
                Text(
                  percentage.toStringAsFixed(0),
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 9,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (data?.hasJournal ?? false)
                    Container(
                      height: 4,
                      width: 4,
                      margin: const EdgeInsets.only(right: 2),
                      decoration: const BoxDecoration(
                        color: AppPalette.cyan,
                        shape: BoxShape.circle,
                      ),
                    ),
                  if ((data?.taskCount ?? 0) > 0)
                    Container(
                      height: 4,
                      width: 4,
                      decoration: BoxDecoration(
                        color: (data!.completedTaskCount == data!.taskCount)
                            ? AppPalette.success
                            : AppPalette.warning,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DaySheet extends StatelessWidget {
  const _DaySheet({required this.day});

  final CalendarDayData day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Formatters.fullDate(day.date),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Productivity',
                  value: day.tracked
                      ? Formatters.percent(day.percentage)
                      : 'Not tracked',
                  icon: Icons.timelapse_rounded,
                ),
              ),
              Expanded(
                child: StatTile(
                  label: 'Tasks done',
                  value: '${day.completedTaskCount}/${day.taskCount}',
                  icon: Icons.task_alt_rounded,
                  accent: context.gtColors.success,
                ),
              ),
              Expanded(
                child: StatTile(
                  label: 'Mood',
                  value: day.mood?.mood.emoji ?? '—',
                  icon: Icons.mood_outlined,
                ),
              ),
            ],
          ),
          if (day.journal != null) ...[
            const SizedBox(height: AppSpacing.lg),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Journal entry',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    day.journal!.bestMoment.isNotEmpty
                        ? day.journal!.bestMoment
                        : day.journal!.reflection.isNotEmpty
                            ? day.journal!.reflection
                            : 'Entry saved',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    context.push(Routes.journalEntry(day.date));
                  },
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(day.hasJournal ? 'Open journal' : 'Write entry'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    context.push(Routes.productivity);
                  },
                  icon: const Icon(Icons.timelapse_rounded, size: 18),
                  label: const Text('Track hours'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

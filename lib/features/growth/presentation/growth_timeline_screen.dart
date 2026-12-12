import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/growth.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/reveal.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/growth_providers.dart';

/// Personal Growth Timeline. Every item comes from stored data: completed
/// tasks, journal entries, habit days, goals, milestones, focus sessions and
/// unlocked achievements.
class GrowthTimelineScreen extends ConsumerWidget {
  const GrowthTimelineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timeline = ref.watch(growthTimelineProvider);

    return AppPage(
      title: 'Growth',
      subtitle: 'Your real progress, one moment at a time',
      actions: [
        IconButton(
          tooltip: 'Achievements',
          onPressed: () => AppNavigation.push(context, Routes.achievements),
          icon: const Icon(Icons.emoji_events_rounded),
        ),
        IconButton(
          tooltip: 'Open analytics',
          onPressed: () => AppNavigation.push(context, Routes.analytics),
          icon: const Icon(Icons.insights_rounded),
        ),
      ],
      child: AsyncStateView<GrowthTimeline>(
        value: timeline,
        loadingLabel: 'Gathering your moments',
        onRetry: () => ref.invalidate(growthTimelineProvider),
        isEmpty: (data) => data.isEmpty,
        emptyBuilder: (context) => EmptyView(
          icon: Icons.auto_graph_rounded,
          title: 'Your timeline starts today',
          message:
              'Complete a task, keep a habit, log a focus session or write a '
              'journal entry. Each real step will appear here.',
          actionLabel: 'Open tasks',
          onAction: () => AppNavigation.push(context, Routes.tasks),
        ),
        builder: (data) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(growthTimelineProvider);
            await ref.read(growthTimelineProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              Reveal(child: _TimelineSummary(timeline: data)),
              const SizedBox(height: AppSpacing.lg),
              SectionHeader(
                'Timeline',
                actionLabel: 'Analytics',
                onAction: () => AppNavigation.push(context, Routes.analytics),
              ),
              ..._monthGroups(context, data.events),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _monthGroups(BuildContext context, List<GrowthEvent> events) {
    final theme = Theme.of(context);
    final widgets = <Widget>[];
    DateTime? currentMonth;
    var index = 0;
    for (final event in events) {
      final month = DateTime(event.day.year, event.day.month);
      if (currentMonth == null ||
          currentMonth.year != month.year ||
          currentMonth.month != month.month) {
        currentMonth = month;
        widgets.add(
          Padding(
            padding: EdgeInsets.only(
              top: widgets.isEmpty ? 0 : AppSpacing.lg,
              bottom: AppSpacing.sm,
            ),
            child: Text(
              Formatters.monthYear(month),
              style: theme.textTheme.labelLarge,
            ),
          ),
        );
      }
      widgets.add(
        Reveal(
          delay: Duration(milliseconds: 30 * (index % 8)),
          child: _EventTile(event: event),
        ),
      );
      index++;
    }
    return widgets;
  }
}

class _TimelineSummary extends StatelessWidget {
  const _TimelineSummary({required this.timeline});

  final GrowthTimeline timeline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    return GlassCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors.accentGradient.first.withValues(alpha: 0.2),
          theme.colorScheme.surfaceContainer.withValues(alpha: 0.9),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Your story so far',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${timeline.completedTasks} '
            '${timeline.completedTasks == 1 ? 'task' : 'tasks'} done · '
            '${timeline.reflections} '
            '${timeline.reflections == 1 ? 'reflection' : 'reflections'} · '
            '${timeline.habitDays} '
            '${timeline.habitDays == 1 ? 'habit day' : 'habit days'}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: _SummaryNumber(
                  value: '${timeline.totalMoments}',
                  label: 'Moments',
                ),
              ),
              Expanded(
                child: _SummaryNumber(
                  value: '${timeline.activeDays}',
                  label: 'Active days',
                ),
              ),
              Expanded(
                child: _SummaryNumber(
                  value: '${timeline.thisMonth}',
                  label: 'This month',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryNumber extends StatelessWidget {
  const _SummaryNumber({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event});

  final GrowthEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final (icon, tint) = switch (event.kind) {
      GrowthEventKind.task => (
        Icons.task_alt_rounded,
        theme.colorScheme.primary,
      ),
      GrowthEventKind.journal => (
        Icons.menu_book_rounded,
        theme.colorScheme.tertiary,
      ),
      GrowthEventKind.habit => (Icons.repeat_rounded, colors.success),
      GrowthEventKind.goal => (Icons.flag_rounded, theme.colorScheme.secondary),
      GrowthEventKind.milestone => (Icons.emoji_flags_rounded, colors.warning),
      GrowthEventKind.focus => (
        Icons.center_focus_strong_rounded,
        theme.colorScheme.primary,
      ),
      GrowthEventKind.achievement => (
        Icons.emoji_events_rounded,
        colors.warning,
      ),
    };
    final detail = event.detail.isEmpty ? event.kind.detail : event.detail;
    final isToday = AppDate.isSameDay(event.day, DateTime.now());

    return GlassCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Icon(icon, size: 20, color: tint),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${event.kind.label} · '
                  '${isToday ? 'Today' : Formatters.dayMonthYear(event.day)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tint,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

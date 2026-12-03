import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/navigation/app_navigation.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/encouraging_labels.dart';
import '../../../domain/insights_engine.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/analytics_providers.dart';
import '../application/insight_providers.dart';
import 'widgets/analytics_charts.dart';

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  DateTime _month = AppDate.startOfMonth(DateTime.now());

  void _shiftMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    if (next.isAfter(AppDate.startOfMonth(DateTime.now()))) return;
    setState(() => _month = next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final analytics = ref.watch(analyticsProvider(_month));

    return Scaffold(
      body: GrowBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Analytics',
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Weekly review',
                      onPressed: () =>
                          AppNavigation.push(context, Routes.weeklyReview),
                      icon: const Icon(Icons.assessment_outlined),
                    ),
                    IconButton(
                      tooltip: 'Calendar',
                      onPressed: () =>
                          AppNavigation.push(context, Routes.calendar),
                      icon: const Icon(Icons.calendar_month_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous month',
                        onPressed: () => _shiftMonth(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Text(
                          Formatters.monthYear(_month),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next month',
                        onPressed: () => _shiftMonth(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: AsyncStateView<AnalyticsData>(
                  value: analytics,
                  loadingLabel: 'Crunching the month',
                  onRetry: () => ref.invalidate(analyticsProvider(_month)),
                  isEmpty: (data) => !data.hasData,
                  emptyBuilder: (context) => EmptyView(
                    icon: Icons.insights_rounded,
                    title: 'No data for ${Formatters.monthYear(_month)}',
                    message:
                        'Track useful and unproductive hours and this month '
                        'will fill with charts.',
                    actionLabel: 'Log hours',
                    onAction: () =>
                        AppNavigation.push(context, Routes.productivity),
                  ),
                  builder: (data) => ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.xxl,
                    ),
                    children: [
                      _HeadlineCard(data: data),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: _MiniStat(
                              label: 'Useful hours',
                              value: Formatters.hoursShort(
                                data.totalUsefulHours,
                              ),
                              icon: Icons.timelapse_rounded,
                              accent: context.gtColors.success,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _MiniStat(
                              label: 'Tasks completed',
                              value: '${data.completedTasks}',
                              icon: Icons.task_alt_rounded,
                              accent: context.gtColors.accentGradient.last,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: _MiniStat(
                              label: 'Best day',
                              value: data.bestDay == null
                                  ? '—'
                                  : Formatters.dayMonth(data.bestDay!.date),
                              caption: data.bestDay == null
                                  ? null
                                  : Formatters.percent(data.bestDay!.value),
                              icon: Icons.trending_up_rounded,
                              accent: AppPalette.success,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _MiniStat(
                              label: 'Weakest day',
                              value: data.worstDay == null
                                  ? '—'
                                  : Formatters.dayMonth(data.worstDay!.date),
                              caption: data.worstDay == null
                                  ? null
                                  : Formatters.percent(data.worstDay!.value),
                              icon: Icons.trending_down_rounded,
                              accent: AppPalette.danger,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      ChartCard(
                        title: 'Productivity',
                        subtitle: 'Daily percentage across the month',
                        child: ProductivityLineChart(
                          series: data.percentageSeries,
                        ),
                      ),
                      ChartCard(
                        title: 'Useful hours',
                        subtitle: 'Hours of focused work per day',
                        child: UsefulHoursBarChart(series: data.usefulSeries),
                      ),
                      ChartCard(
                        title: 'Weekly growth',
                        subtitle: 'Average productivity per week',
                        hasData: data.weeklyGrowth.isNotEmpty,
                        child: WeeklyGrowthChart(points: data.weeklyGrowth),
                      ),
                      ChartCard(
                        title: 'Mood distribution',
                        subtitle: '${data.mood.total} entries this month',
                        hasData: data.mood.total > 0,
                        child: MoodDistributionChart(
                          counts: data.mood.counts,
                          total: data.mood.total,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SectionHeader('Insights from your data'),
                      const _InsightsList(),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Insights are generated by local statistical rules on '
                        'this device. No external AI service is used.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeadlineCard extends StatelessWidget {
  const _HeadlineCard({required this.data});

  final AnalyticsData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final growth = data.growth;

    return GlassCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors.accentGradient.first.withValues(alpha: 0.22),
          theme.colorScheme.surfaceContainer.withValues(alpha: 0.9),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Average productivity', style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            EncouragingLabels.productivity(data.average),
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Formatters.percent(data.average, decimals: 1),
                style: theme.textTheme.displaySmall,
              ),
              const SizedBox(width: AppSpacing.md),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: growth == null
                    ? PillLabel(
                        label: 'Building baseline',
                        icon: Icons.flag_outlined,
                        color: theme.colorScheme.onSurfaceVariant,
                      )
                    : PillLabel(
                        label: Formatters.signedPercent(growth),
                        icon: growth >= 0
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        color: growth >= 0 ? colors.success : colors.danger,
                      ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            data.previousAverage == 0
                ? 'No previous month to compare yet.'
                : 'Previous month: '
                      '${Formatters.percent(data.previousAverage, decimals: 1)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: data.average / 100),
              duration: const Duration(milliseconds: 800),
              builder: (context, value, _) =>
                  LinearProgressIndicator(value: value, minHeight: 10),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    this.caption,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: StatTile(
        label: label,
        value: value,
        caption: caption,
        icon: icon,
        accent: accent,
      ),
    );
  }
}

class _InsightsList extends ConsumerWidget {
  const _InsightsList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final insights = ref.watch(insightsProvider);

    return insights.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: LoadingView(label: 'Reading your patterns'),
      ),
      error: (error, _) => EmptyView(
        title: 'Insights unavailable',
        message: 'Your analytics still work. Try again in a moment.',
        icon: Icons.auto_awesome_rounded,
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(insightsProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyView(
            title: 'Not enough data yet',
            icon: Icons.auto_awesome_rounded,
          );
        }
        return Column(
          children: [
            for (final insight in items)
              GlassCard(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _iconFor(insight.tone),
                      color: _colorFor(insight.tone, context),
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            insight.title,
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            insight.message,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  static IconData _iconFor(InsightTone tone) => switch (tone) {
    InsightTone.positive => Icons.trending_up_rounded,
    InsightTone.warning => Icons.warning_amber_rounded,
    InsightTone.tip => Icons.lightbulb_outline_rounded,
    InsightTone.neutral => Icons.info_outline_rounded,
  };

  static Color _colorFor(InsightTone tone, BuildContext context) {
    final colors = context.gtColors;
    return switch (tone) {
      InsightTone.positive => colors.success,
      InsightTone.warning => colors.warning,
      InsightTone.tip => Theme.of(context).colorScheme.primary,
      InsightTone.neutral => Theme.of(context).colorScheme.onSurfaceVariant,
    };
  }
}

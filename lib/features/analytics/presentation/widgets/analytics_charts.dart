import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/productivity_calculator.dart';
import '../../../../shared/widgets/glass_card.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../application/analytics_providers.dart';

/// Card wrapper so every chart shares padding, title and empty handling.
class ChartCard extends StatelessWidget {
  const ChartCard({
    required this.title,
    required this.child,
    super.key,
    this.subtitle,
    this.height = 220,
    this.hasData = true,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final double height;
  final bool hasData;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          if (subtitle != null)
            Text(subtitle!, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: height,
            child: hasData
                ? child
                : const EmptyView(
                    title: 'Not enough data for this chart',
                    icon: Icons.bar_chart_rounded,
                  ),
          ),
        ],
      ),
    );
  }
}

class ProductivityLineChart extends StatelessWidget {
  const ProductivityLineChart({required this.series, super.key});

  final List<DailyMetric> series;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    // Missing days become null spots, which break the line instead of drawing
    // a fake 0% reading.
    final spots = [
      for (var index = 0; index < series.length; index++)
        series[index].hasData
            ? FlSpot(index.toDouble(), series[index].value)
            : FlSpot.nullSpot,
    ];

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: 100,
        minX: 0,
        maxX: (series.length - 1).toDouble(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 25,
          getDrawingHorizontalLine: (value) =>
              FlLine(color: colors.chartGrid, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              interval: 25,
              getTitlesWidget: (value, meta) =>
                  Text('${value.toInt()}%', style: theme.textTheme.labelSmall),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: 5,
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index < 0 || index >= series.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${series[index].date.day}',
                    style: theme.textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) => spots.map((spot) {
              if (spot.isNull()) return null;
              final date = series[spot.x.round()].date;
              return LineTooltipItem(
                '${Formatters.dayMonth(date)}\n${spot.y.toStringAsFixed(0)}%',
                theme.textTheme.labelSmall!.copyWith(color: Colors.white),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.28,
            barWidth: 3,
            color: colors.accentGradient.first,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.accentGradient.first.withValues(alpha: 0.35),
                  colors.accentGradient.first.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class UsefulHoursBarChart extends StatelessWidget {
  const UsefulHoursBarChart({required this.series, super.key});

  final List<DailyMetric> series;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final maxValue = series.fold<double>(
      0,
      (max, metric) => metric.value > max ? metric.value : max,
    );

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxValue == 0 ? 4 : (maxValue + 1).ceilToDouble(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (value) =>
              FlLine(color: colors.chartGrid, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (value, meta) => Text(
                Formatters.hours(value),
                style: theme.textTheme.labelSmall,
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: 5,
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index < 0 || index >= series.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${series[index].date.day}',
                    style: theme.textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final date = series[group.x].date;
              return BarTooltipItem(
                '${Formatters.dayMonth(date)}\n'
                '${Formatters.hoursShort(rod.toY)}',
                theme.textTheme.labelSmall!.copyWith(color: Colors.white),
              );
            },
          ),
        ),
        // A day without a record gets no bar at all, so it reads as missing
        // rather than as zero tracked hours.
        barGroups: [
          for (var index = 0; index < series.length; index++)
            BarChartGroupData(
              x: index,
              barRods: series[index].hasData
                  ? [
                      BarChartRodData(
                        toY: series[index].value,
                        width: 7,
                        borderRadius: BorderRadius.circular(4),
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            colors.accentGradient.first.withValues(alpha: 0.55),
                            AppPalette.cyan,
                          ],
                        ),
                      ),
                    ]
                  : const [],
            ),
        ],
      ),
    );
  }
}

class MoodDistributionChart extends StatelessWidget {
  const MoodDistributionChart({
    required this.counts,
    super.key,
    this.total = 0,
  });

  final Map<MoodType, int> counts;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final sections = <PieChartSectionData>[];
    for (final mood in MoodType.values) {
      final count = counts[mood] ?? 0;
      if (count == 0) continue;
      sections.add(
        PieChartSectionData(
          value: count.toDouble(),
          color: colors.moodColors[mood.dbValue],
          radius: 56,
          title: '${((count / total) * 100).round()}%',
          titleStyle: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: PieChart(
            PieChartData(
              sections: sections,
              sectionsSpace: 3,
              centerSpaceRadius: 42,
              startDegreeOffset: -90,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final mood in MoodType.values)
              if ((counts[mood] ?? 0) > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        height: 10,
                        width: 10,
                        decoration: BoxDecoration(
                          color: colors.moodColors[mood.dbValue],
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '${mood.label} · ${counts[mood]}',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
            if (sections.isEmpty)
              Text('No moods logged', style: theme.textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}

class WeeklyGrowthChart extends StatelessWidget {
  const WeeklyGrowthChart({required this.points, super.key});

  final List<WeeklyGrowthPoint> points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: 100,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 25,
          getDrawingHorizontalLine: (value) =>
              FlLine(color: colors.chartGrid, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              interval: 25,
              getTitlesWidget: (value, meta) =>
                  Text('${value.toInt()}%', style: theme.textTheme.labelSmall),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index < 0 || index >= points.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    points[index].label,
                    style: theme.textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var index = 0; index < points.length; index++)
            BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: points[index].average,
                  width: 22,
                  borderRadius: BorderRadius.circular(6),
                  color: colors.accentGradient.last.withValues(alpha: 0.85),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

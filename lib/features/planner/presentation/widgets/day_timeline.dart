import 'package:flutter/material.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/utils/minute_time.dart';
import '../../../../data/database/app_database.dart';
import '../../../../shared/widgets/glass_card.dart';

/// Visual daily timeline. Blocks are positioned by their real start and end
/// minutes so gaps and overlaps are immediately visible.
class DayTimeline extends StatelessWidget {
  const DayTimeline({
    required this.day,
    required this.blocks,
    required this.onBlockTap,
    super.key,
    this.startHour = 6,
    this.endHour = 23,
  });

  final DateTime day;
  final List<ScheduleBlock> blocks;
  final ValueChanged<ScheduleBlock> onBlockTap;
  final int startHour;
  final int endHour;

  static const double hourHeight = 62;

  int get _startMinute => startHour * 60;
  double get _totalHeight => (endHour - startHour) * hourHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final now = DateTime.now();
    final nowMinute = now.hour * 60 + now.minute;
    final showNow =
        AppDate.isSameDay(day, now) &&
        nowMinute >= _startMinute &&
        nowMinute <= endHour * 60;

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: SizedBox(
        height: _totalHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 46,
              child: Column(
                children: [
                  for (var hour = startHour; hour < endHour; hour++)
                    SizedBox(
                      height: hourHeight,
                      child: Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            right: AppSpacing.sm,
                            top: 2,
                          ),
                          child: Text(
                            MinuteTime.format(hour * 60),
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  for (var hour = startHour; hour < endHour; hour++)
                    Positioned(
                      top: (hour - startHour) * hourHeight,
                      left: 0,
                      right: 0,
                      child: Container(height: 1, color: colors.chartGrid),
                    ),
                  for (final block in blocks)
                    _TimelineBlock(
                      block: block,
                      top: (block.startMinute - _startMinute) / 60 * hourHeight,
                      height:
                          ((block.endMinute - block.startMinute) /
                                  60 *
                                  hourHeight)
                              .clamp(30, _totalHeight)
                              .toDouble(),
                      onTap: () => onBlockTap(block),
                    ),
                  if (showNow)
                    Positioned(
                      top: (nowMinute - _startMinute) / 60 * hourHeight,
                      left: 0,
                      right: 0,
                      child: Row(
                        children: [
                          Container(
                            height: 8,
                            width: 8,
                            decoration: BoxDecoration(
                              color: colors.danger,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 2,
                              color: colors.danger.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (blocks.isEmpty)
                    const Positioned.fill(
                      child: IgnorePointer(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: EdgeInsets.only(
                              top: AppSpacing.xl,
                              left: AppSpacing.lg,
                              right: AppSpacing.lg,
                            ),
                            child: Text(
                              'No blocks yet — add one to shape the day.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineBlock extends StatelessWidget {
  const _TimelineBlock({
    required this.block,
    required this.top,
    required this.height,
    required this.onTap,
  });

  final ScheduleBlock block;
  final double top;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final (tint, icon) = switch (block.kind) {
      ScheduleKind.task => (theme.colorScheme.primary, Icons.task_alt_rounded),
      ScheduleKind.focus => (
        AppPalette.cyan,
        Icons.center_focus_strong_rounded,
      ),
      ScheduleKind.rest => (colors.success, Icons.local_cafe_rounded),
      ScheduleKind.personal => (
        AppPalette.purple,
        Icons.self_improvement_rounded,
      ),
      ScheduleKind.other => (
        theme.colorScheme.secondary,
        Icons.schedule_rounded,
      ),
    };

    return Positioned(
      top: top,
      left: AppSpacing.xs,
      right: AppSpacing.xs,
      height: height,
      child: Semantics(
        button: true,
        label:
            '${block.title}, ${MinuteTime.formatRange(block.startMinute, block.endMinute)}',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.18),
                border: Border(left: BorderSide(color: tint, width: 4)),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
              child: Row(
                children: [
                  Icon(icon, size: 14, color: tint),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          block.title,
                          maxLines: height < 44 ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        if (height >= 44)
                          Text(
                            MinuteTime.formatRange(
                              block.startMinute,
                              block.endMinute,
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: tint,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (block.reminderMinutes >= 0 && height >= 44)
                    Icon(
                      Icons.notifications_active_outlined,
                      size: 14,
                      color: tint,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

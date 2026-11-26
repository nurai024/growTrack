import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/enums.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/mood_repository.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/mood_providers.dart';

class MoodScreen extends ConsumerWidget {
  const MoodScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mood'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: GrowBackground(
        child: SafeArea(
          top: false,
          child: AsyncStateView<MoodDay?>(
            value: ref.watch(moodDayProvider(AppDate.today())),
            loadingLabel: 'Loading today\'s mood',
            onRetry: () =>
                ref.invalidate(moodDayProvider(AppDate.today())),
            builder: (existing) => _MoodBody(
              key: ValueKey('mood-${AppDate.isoDay(AppDate.today())}'),
              existing: existing,
            ),
          ),
        ),
      ),
    );
  }
}

class _MoodBody extends ConsumerStatefulWidget {
  const _MoodBody({required this.existing, super.key});

  final MoodDay? existing;

  @override
  ConsumerState<_MoodBody> createState() => _MoodBodyState();
}

class _MoodBodyState extends ConsumerState<_MoodBody> {
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _note.text = widget.existing?.note ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final mood = widget.existing?.mood;
      if (mood != null && mounted) {
        ref.read(moodControllerProvider.notifier).select(mood);
      }
    });
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final controller = ref.read(moodControllerProvider.notifier);
    final selected = ref.read(moodControllerProvider);
    if (selected == null) {
      showAppSnackBar(context, 'Pick how you feel first.', isError: true);
      return;
    }
    setState(() => _saving = true);
    final ok = await controller.save(note: _note.text);
    if (!mounted) return;
    setState(() => _saving = false);
    showAppSnackBar(
      context,
      ok ? 'Mood saved' : 'Could not save your mood.',
      isError: !ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = ref.watch(moodControllerProvider);
    final stats = ref.watch(moodStatisticsProvider);
    final history = ref.watch(moodDaysProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        Text('How do you feel today?', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          Formatters.fullDate(DateTime.now()),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.lg),
        GlassCard(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final mood in MoodType.values)
                    Expanded(
                      child: _MoodChoice(
                        mood: mood,
                        selected: selected == mood,
                        onTap: () => ref
                            .read(moodControllerProvider.notifier)
                            .select(mood),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _note,
                maxLength: 140,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Optional note about today',
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              GradientButton(
                label: widget.existing == null ? 'Save mood' : 'Update mood',
                icon: Icons.favorite_outline_rounded,
                busy: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
        if (widget.existing != null) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Saved as ${widget.existing!.mood.emoji} ${widget.existing!.mood.label}',
                style: theme.textTheme.bodySmall,
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () async {
                  await ref
                      .read(moodControllerProvider.notifier)
                      .clear();
                  if (!context.mounted) return;
                  showAppSnackBar(context, 'Mood removed');
                },
                icon: const Icon(Icons.close_rounded, size: 16),
                label: const Text('Remove'),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        SectionHeader('Mood statistics'),
        stats.when(
          loading: () => const LoadingView(),
          error: (error, _) => const EmptyView(
            title: 'Statistics unavailable',
            icon: Icons.bar_chart_rounded,
          ),
          data: (data) => _MoodStatsCard(stats: data),
        ),
        const SizedBox(height: AppSpacing.xl),
        SectionHeader('Mood history'),
        history.when(
          loading: () => const LoadingView(),
          error: (error, _) => EmptyView(
            title: 'Could not load history',
            icon: Icons.error_outline_rounded,
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(moodDaysProvider),
          ),
          data: (days) {
            if (days.isEmpty) {
              return const EmptyView(
                icon: Icons.mood_rounded,
                title: 'No moods logged yet',
                message: 'Your history appears here after your first entry.',
              );
            }
            final recent = days.reversed.take(14).toList();
            return Column(
              children: [
                for (final day in recent)
                  GlassCard(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        Text(
                          day.mood.emoji,
                          style: const TextStyle(fontSize: 22),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                day.mood.label,
                                style: theme.textTheme.titleSmall,
                              ),
                              if (day.note.isNotEmpty)
                                Text(
                                  day.note,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        Text(
                          Formatters.dayMonth(day.date),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _MoodChoice extends StatelessWidget {
  const _MoodChoice({
    required this.mood,
    required this.selected,
    required this.onTap,
  });

  final MoodType mood;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = context.gtColors.moodColors[mood.dbValue] ?? theme.colorScheme.primary;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Mood ${mood.label}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.18) : Colors.transparent,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: selected ? color : Colors.transparent,
            ),
          ),
          child: Column(
            children: [
              AnimatedScale(
                scale: selected ? 1.18 : 1,
                duration: const Duration(milliseconds: 220),
                child: Text(
                  mood.emoji,
                  style: const TextStyle(fontSize: 26),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                mood.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: selected ? color : theme.colorScheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoodStatsCard extends StatelessWidget {
  const _MoodStatsCard({required this.stats});

  final MoodStatistics stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (stats.total == 0) {
      return const EmptyView(
        icon: Icons.pie_chart_outline_rounded,
        title: 'No statistics yet',
        message: 'Log a few moods to see your distribution.',
      );
    }

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${stats.total} entries',
                style: theme.textTheme.bodySmall,
              ),
              const Spacer(),
              if (stats.dominant != null)
                PillLabel(
                  label: 'Mostly ${stats.dominant!.label}',
                  color: context.gtColors.moodColors[stats.dominant!.dbValue],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          for (final mood in MoodType.values) ...[
            Row(
              children: [
                SizedBox(
                  width: 26,
                  child: Text(
                    mood.emoji,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                SizedBox(
                  width: 62,
                  child: Text(
                    mood.label,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius:
                        BorderRadius.circular(AppSpacing.radiusPill),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: stats.ratio(mood)),
                      duration: const Duration(milliseconds: 600),
                      builder: (context, value, _) => LinearProgressIndicator(
                        value: value,
                        minHeight: 8,
                        color: context.gtColors.moodColors[mood.dbValue],
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                SizedBox(
                  width: 34,
                  child: Text(
                    '${(stats.ratio(mood) * 100).round()}%',
                    textAlign: TextAlign.right,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (stats.averageScore != null) ...[
            const Divider(),
            Row(
              children: [
                Icon(
                  Icons.trending_up_rounded,
                  size: 18,
                  color: AppPalette.cyan,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Average mood score ${stats.averageScore!.toStringAsFixed(1)} / 5',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/navigation/app_navigation.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/encouraging_labels.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/journal_providers.dart';

class JournalScreen extends ConsumerWidget {
  const JournalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entries = ref.watch(journalEntriesProvider);
    final today = AppDate.today();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            AppNavigation.push(context, Routes.journalEntry(today)),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Write today'),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Journal', style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Memorable Moment of the Day',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: _TodayCard(
                  entries: entries.value ?? const [],
                  onTap: () =>
                      AppNavigation.push(context, Routes.journalEntry(today)),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: _WeekCard(entries: entries.value ?? const []),
              ),
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: SectionHeader(
                  'Previous entries',
                  padding: EdgeInsets.zero,
                  actionLabel: entries.value == null
                      ? null
                      : '${entries.value!.length} total',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: AsyncStateView<List<JournalEntry>>(
                  value: entries,
                  onRetry: () => ref.invalidate(journalEntriesProvider),
                  loadingLabel: 'Opening your journal',
                  isEmpty: (data) => data.isEmpty,
                  emptyBuilder: (context) => EmptyView(
                    icon: Icons.auto_stories_rounded,
                    title: 'Your journal is empty',
                    message:
                        'Capture the best moment of your day, what you learned '
                        'and what you want to remember.',
                    actionLabel: 'Write today\'s entry',
                    onAction: () =>
                        AppNavigation.push(context, Routes.journalEntry(today)),
                  ),
                  builder: (data) => ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      120,
                    ),
                    itemCount: data.length,
                    itemBuilder: (context, index) {
                      final entry = data[index];
                      return _EntryCard(
                        entry: entry,
                        onTap: () => AppNavigation.push(
                          context,
                          Routes.journalEntry(entry.date),
                        ),
                      );
                    },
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

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.entries, required this.onTap});

  final List<JournalEntry> entries;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final today = AppDate.today();
    JournalEntry? todayEntry;
    for (final entry in entries) {
      if (AppDate.isSameDay(entry.date, today)) todayEntry = entry;
    }

    return GlassCard(
      onTap: onTap,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppPalette.purple.withValues(alpha: 0.28),
          theme.colorScheme.surfaceContainer.withValues(alpha: 0.9),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.12),
            ),
            child: Icon(
              todayEntry == null
                  ? Icons.edit_note_rounded
                  : Icons.check_circle_outline_rounded,
              color: colors.accentGradient.last,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Formatters.fullDate(today),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  todayEntry == null
                      ? 'What was your best moment?'
                      : todayEntry.bestMoment.isEmpty
                      ? 'Entry saved for today'
                      : todayEntry.bestMoment,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

/// Weekly reflection and review entry points. The count is computed from the
/// same journal rows the list below shows.
class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.entries});

  final List<JournalEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    final weekStart = AppDate.startOfWeek(AppDate.today());
    final weekEnd = AppDate.addDays(weekStart, 7);
    final days = entries
        .where(
          (entry) =>
              !entry.date.isBefore(weekStart) && entry.date.isBefore(weekEnd),
        )
        .length;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.insights_rounded,
                size: 18,
                color: colors.accentGradient.first,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'You journaled $days of 7 days this week',
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            EncouragingLabels.journalConsistency(days),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      AppNavigation.push(context, Routes.weeklyReflection),
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('Reflect'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () =>
                      AppNavigation.push(context, Routes.weeklyReview),
                  icon: const Icon(Icons.assessment_outlined, size: 18),
                  label: const Text('Review'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry, required this.onTap});

  final JournalEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                Formatters.weekday(entry.date),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  Formatters.dayMonthYear(entry.date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              PillLabel(
                label: 'Energy ${entry.energyLevel}/5',
                icon: Icons.bolt_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          if (entry.bestMoment.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              entry.bestMoment,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall,
            ),
          ],
          if (entry.gratitude.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.favorite_outline_rounded,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    entry.gratitude,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
          if (entry.reflection.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              entry.reflection,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

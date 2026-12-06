import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../domain/trash.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../data/providers/di_providers.dart';
import '../application/data_management_providers.dart';

/// Everything that was deleted in the last 30 days, with restore and permanent
/// deletion. The retention sweep in [trashProvider] handles automatic cleanup.
class RecentlyDeletedScreen extends ConsumerWidget {
  const RecentlyDeletedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(trashProvider);

    return AppPage(
      title: 'Recently deleted',
      subtitle: 'Kept for 30 days, then removed automatically',
      onBack: () => Navigator.of(context).maybePop(),
      actions: [
        entries.maybeWhen(
          data: (items) => items.isEmpty
              ? const SizedBox.shrink()
              : TextButton(
                  onPressed: () => _emptyTrash(context, ref),
                  child: const Text('Empty'),
                ),
          orElse: () => const SizedBox.shrink(),
        ),
      ],
      child: AsyncStateView<List<TrashEntry>>(
        value: entries,
        loadingLabel: 'Checking Recently Deleted',
        onRetry: () => ref.invalidate(trashProvider),
        isEmpty: (items) => items.isEmpty,
        emptyBuilder: (context) => const EmptyView(
          icon: Icons.delete_sweep_outlined,
          title: 'Nothing deleted',
          message:
              'Deleted tasks, habits, journal entries, goals and milestones '
              'wait here for 30 days before they are removed for good.',
        ),
        builder: (items) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: [
            GlassCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.shield_outlined, size: 20),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Restoring brings an item back exactly as it was. '
                      'Permanent deletion cannot be undone. Items restore '
                      'independently of the daily retention cleanup.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final entry in items)
              _TrashTile(entry: entry),
          ],
        ),
      ),
    );
  }

  Future<void> _emptyTrash(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirm(
      context,
      title: 'Permanently delete everything?',
      message:
          'All items in Recently Deleted will be erased immediately. This '
          'cannot be undone.',
      action: 'Delete all',
    );
    if (!confirmed || !context.mounted) return;
    final entries = await ref.read(trashRepositoryProvider).load();
    for (final entry in entries) {
      await ref.read(trashRepositoryProvider).deletePermanently(entry);
    }
    if (!context.mounted) return;
    showAppSnackBar(context, 'Recently Deleted is now empty');
  }
}

class _TrashTile extends ConsumerWidget {
  const _TrashTile({required this.entry});

  final TrashEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final icon = switch (entry.category) {
      TrashCategory.task => Icons.checklist_rounded,
      TrashCategory.habit => Icons.repeat_rounded,
      TrashCategory.journal => Icons.menu_book_rounded,
      TrashCategory.goal => Icons.flag_rounded,
      TrashCategory.milestone => Icons.emoji_flags_rounded,
    };

    return GlassCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.category.label} · ${entry.subtitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  entry.daysRemaining == 0
                      ? 'Removed today when cleanup runs'
                      : '${entry.daysRemaining} day'
                            '${entry.daysRemaining == 1 ? '' : 's'} left',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Restore ${entry.title}',
            onPressed: () async {
              await ref.read(trashRepositoryProvider).restore(entry);
              if (!context.mounted) return;
              showAppSnackBar(context, '${entry.category.label} restored');
            },
            icon: const Icon(Icons.restore_rounded),
          ),
          IconButton(
            tooltip: 'Delete permanently',
            color: theme.colorScheme.error,
            onPressed: () => _deleteForever(context, ref),
            icon: const Icon(Icons.delete_forever_rounded),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteForever(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirm(
      context,
      title: 'Delete permanently?',
      message:
          '"${entry.title}" will be erased immediately. This cannot be undone.',
      action: 'Delete forever',
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(trashRepositoryProvider).deletePermanently(entry);
    if (!context.mounted) return;
    showAppSnackBar(context, '${entry.category.label} permanently deleted');
  }
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}

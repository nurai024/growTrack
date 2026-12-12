import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/backup/backup_document.dart';
import '../../../data/backup/backup_importer.dart';
import '../../../data/backup/backup_manager.dart';
import '../../../data/providers/di_providers.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../achievements/application/achievement_providers.dart';
import '../../analytics/application/insight_providers.dart';
import '../../authentication/application/session_controller.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../../mood/application/mood_providers.dart';
import '../../productivity/application/productivity_providers.dart';
import '../application/data_management_providers.dart';
import '../application/settings_providers.dart';

/// Backup, restore, storage overview and Recently Deleted in one place.
class DataManagementScreen extends ConsumerStatefulWidget {
  const DataManagementScreen({super.key});

  @override
  ConsumerState<DataManagementScreen> createState() =>
      _DataManagementScreenState();
}

class _DataManagementScreenState extends ConsumerState<DataManagementScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final inventory = ref.watch(dataInventoryProvider);
    final backups = ref.watch(localBackupsProvider);
    final trash = ref.watch(trashProvider);

    return AppPage(
      title: 'Data management',
      subtitle: 'Everything stays on this device',
      onBack: () => Navigator.of(context).maybePop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          SectionHeader('Your data', padding: EdgeInsets.zero),
          GlassCard(
            child: AsyncStateView<DataInventory>(
              value: inventory,
              loadingLabel: 'Counting your records',
              onRetry: () => ref.invalidate(dataInventoryProvider),
              builder: (data) => Column(
                children: [
                  Wrap(
                    spacing: AppSpacing.xl,
                    runSpacing: AppSpacing.md,
                    children: [
                      _Count(
                        label: _plural(data.tasks, 'Task', 'Tasks'),
                        value: data.tasks,
                      ),
                      _Count(
                        label: _plural(data.subtasks, 'Subtask', 'Subtasks'),
                        value: data.subtasks,
                      ),
                      _Count(
                        label: _plural(
                          data.journalEntries,
                          'Journal entry',
                          'Journal entries',
                        ),
                        value: data.journalEntries,
                      ),
                      _Count(
                        label: _plural(data.habits, 'Habit', 'Habits'),
                        value: data.habits,
                      ),
                      _Count(
                        label: _plural(data.longTermGoals, 'Goal', 'Goals'),
                        value: data.longTermGoals,
                      ),
                      _Count(
                        label: _plural(
                          data.milestones,
                          'Milestone',
                          'Milestones',
                        ),
                        value: data.milestones,
                      ),
                      _Count(
                        label: _plural(
                          data.focusSessions,
                          'Focus session',
                          'Focus sessions',
                        ),
                        value: data.focusSessions,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'All data is stored locally in SQLite. Backups are plain '
                    'JSON files: keep them somewhere safe because they contain '
                    'your personal notes.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader('Backup & restore', padding: EdgeInsets.zero),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.backup_rounded),
                  title: const Text('Create a backup'),
                  subtitle: const Text(
                    'Save every task, note, habit, goal and statistic as JSON',
                  ),
                  enabled: !_busy,
                  onTap: _busy ? null : _createBackup,
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.restore_page_rounded),
                  title: const Text('Restore from a file'),
                  subtitle: const Text(
                    'Validate a backup, then merge it or replace this device',
                  ),
                  enabled: !_busy,
                  onTap: _busy ? null : _restoreFromFile,
                ),
                if (_busy) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const LinearProgressIndicator(),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Working on your backup…',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(
            'Backups on this device',
            padding: EdgeInsets.zero,
            actionLabel: 'Refresh',
            onAction: () => ref.invalidate(localBackupsProvider),
          ),
          backups.when(
            loading: () => const GlassCard(
              child: SizedBox(
                height: 48,
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
            error: (error, _) =>
                GlassCard(child: Text('Could not list backups: $error')),
            data: (files) => files.isEmpty
                ? const GlassCard(
                    child: Text(
                      'No local backups yet. The app keeps the 10 most recent; '
                      'replace imports always create a safety copy first.',
                    ),
                  )
                : GlassCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var index = 0; index < files.length; index++) ...[
                          _BackupTile(
                            file: files[index],
                            busy: _busy,
                            onRestore: () =>
                                _restoreFromPath(files[index].path),
                            onSaveCopy: () => _saveCopy(files[index]),
                          ),
                          if (index < files.length - 1)
                            const Divider(height: 1),
                        ],
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader('Recently deleted', padding: EdgeInsets.zero),
          GlassCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
              ),
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text('Recently Deleted'),
              subtitle: Text(
                trash.maybeWhen(
                  data: (items) => items.isEmpty
                      ? 'Nothing waiting; cleanup runs automatically'
                      : '${items.length} item${items.length == 1 ? '' : 's'} '
                            'kept for 30 days',
                  orElse: () => 'Checking deleted items',
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => AppNavigation.push(context, Routes.recentlyDeleted),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          GlassCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 20,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Merge keeps what is already here and adds the backup with '
                    'fresh internal IDs, so nothing is overwritten. Replace '
                    'erases this device and installs the backup exactly; a '
                    'safety backup is taken automatically before it starts.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _createBackup() async {
    await _run(() async {
      final info = await ref.read(backupManagerProvider).createBackup();
      ref.invalidate(localBackupsProvider);
      final saved = await _saveCopy(info);
      if (!mounted) return;
      showAppSnackBar(
        context,
        saved
            ? 'Backup saved (${_size(info.sizeBytes)})'
            : 'Backup created and kept in the app (${_size(info.sizeBytes)})',
      );
    });
  }

  Future<void> _restoreFromFile() async {
    try {
      final picked = await FilePicker.pickFiles(
        dialogTitle: 'Choose a GrowTrack backup',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (picked.isEmpty) return;
      final bytes = await picked.single.readAsBytes();
      final document = BackupDocument.decode(utf8.decode(bytes));
      if (!mounted) return;
      await _confirmRestore(document);
    } on BackupValidationException catch (error) {
      if (!mounted) return;
      showAppSnackBar(context, error.message, isError: true);
    } on FileSystemException catch (error) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Could not open that file: ${error.message}',
        isError: true,
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnackBar(context, 'Restore failed: $error', isError: true);
    }
  }

  Future<void> _restoreFromPath(String path) async {
    await _run(() async {
      final document = await ref.read(backupManagerProvider).read(path);
      if (!mounted) return;
      await _confirmRestore(document);
    });
  }

  Future<void> _confirmRestore(BackupDocument document) async {
    final mode = await showDialog<ImportMode>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore this backup?'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Made ${Formatters.dayMonthYear(document.exportedAt)} '
                'by GrowTrack ${document.appVersion} '
                '(schema v${document.schemaVersion}).',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('${document.rowCount} records in this file:'),
              const SizedBox(height: AppSpacing.xs),
              for (final entry in document.tableCounts.entries)
                if (entry.value > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      '${entry.key.replaceAll('_', ' ')}: ${entry.value}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Merge adds missing records and keeps your current data. '
                'Replace erases this device first, after an automatic safety '
                'backup.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, ImportMode.merge),
            child: const Text('Merge'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ImportMode.replace),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
    if (mode == null || !mounted) return;

    if (mode == ImportMode.replace) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Replace all data?'),
          content: const Text(
            'Every task, journal entry, habit, goal, statistic and setting on '
            'this device will be replaced by the backup. A safety backup of '
            'the current data is created first and kept in the app.',
          ),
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
              child: const Text('Replace everything'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    await _run(() async {
      final summary = await ref
          .read(backupManagerProvider)
          .restore(document, mode: mode);
      await _refreshAfterRestore();
      if (!mounted) return;
      final action = mode == ImportMode.merge ? 'Merged' : 'Restored';
      final safety = summary.safetyBackupPath == null
          ? ''
          : ' Safety copy: ${summary.safetyBackupPath!.split('/').last}.';
      showAppSnackBar(
        context,
        '$action ${summary.inserted} records, skipped ${summary.skipped}'
        '${summary.updated > 0 ? ', updated ${summary.updated}' : ''}.$safety',
      );
    });
  }

  Future<void> _refreshAfterRestore() async {
    if (!mounted) return;
    final settings = await ref.read(settingsRepositoryProvider).ensureRow();
    await ref.read(settingsRepositoryProvider).applyRestoredSettings(settings);
    ref.invalidate(settingsStreamProvider);
    ref.invalidate(themeControllerProvider);
    ref.invalidate(sessionProvider);
    ref.invalidate(dataInventoryProvider);
    ref.invalidate(localBackupsProvider);
    ref.invalidate(trashProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(insightsProvider);
    ref.invalidate(achievementsProvider);
    ref.invalidate(productivityDaysProvider);
    ref.invalidate(moodDaysProvider);
  }

  Future<bool> _saveCopy(BackupFileInfo info) async {
    try {
      final bytes = await File(info.path).readAsBytes();
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Save GrowTrack backup',
        fileName: info.name,
        mimeType: 'application/json',
        bytes: bytes,
      );
      return saved != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on BackupValidationException catch (error) {
      if (mounted) showAppSnackBar(context, error.message, isError: true);
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, 'Something went wrong: $error', isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _size(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$value',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _BackupTile extends StatelessWidget {
  const _BackupTile({
    required this.file,
    required this.busy,
    required this.onRestore,
    required this.onSaveCopy,
  });

  final BackupFileInfo file;
  final bool busy;
  final VoidCallback onRestore;
  final VoidCallback onSaveCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      leading: Icon(
        file.isSafety ? Icons.health_and_safety_rounded : Icons.archive_rounded,
        color: file.isSafety ? theme.colorScheme.tertiary : null,
      ),
      title: Text(
        file.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium,
      ),
      subtitle: Text(
        '${Formatters.dayMonthYear(file.createdAt)} · '
        '${Formatters.time(file.createdAt)}'
        '${file.isSafety ? ' · Safety copy' : ''}',
        style: theme.textTheme.bodySmall,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Save a copy',
            onPressed: busy ? null : onSaveCopy,
            icon: const Icon(Icons.ios_share_rounded, size: 20),
          ),
          IconButton(
            tooltip: 'Restore this backup',
            onPressed: busy ? null : onRestore,
            icon: const Icon(Icons.restore_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

/// Uses the singular label for exactly one record, matching the rest of the UI.
String _plural(int count, String singular, String plural) =>
    count == 1 ? singular : plural;

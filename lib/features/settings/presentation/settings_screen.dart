import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/navigation/app_navigation.dart';

import '../../../core/constants/enums.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/services/background_service.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../achievements/application/achievement_providers.dart';
import '../../authentication/application/session_controller.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../../mood/application/mood_providers.dart';
import '../../productivity/application/productivity_providers.dart';
import '../application/data_management_providers.dart';
import '../application/settings_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _runningBackground = false;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsStreamProvider);
    final themePreference = ref.watch(themeControllerProvider);
    final session = ref.watch(sessionProvider);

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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Profile',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Text(
                            'Your space, preferences and data',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Profile',
                      onPressed: () =>
                          AppNavigation.push(context, Routes.profile),
                      icon: const Icon(Icons.person_outline_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: AsyncStateView<UserSetting>(
                  value: settings,
                  loadingLabel: 'Loading your preferences',
                  onRetry: () => ref.invalidate(settingsStreamProvider),
                  builder: (data) => ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.xxl,
                    ),
                    children: [
                      SectionHeader('Appearance', padding: EdgeInsets.zero),
                      GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Theme',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            SegmentedButton<ThemePreference>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: ThemePreference.system,
                                  icon: Icon(Icons.brightness_auto_rounded),
                                  label: Text('System'),
                                ),
                                ButtonSegment(
                                  value: ThemePreference.light,
                                  icon: Icon(Icons.light_mode_rounded),
                                  label: Text('Light'),
                                ),
                                ButtonSegment(
                                  value: ThemePreference.dark,
                                  icon: Icon(Icons.dark_mode_rounded),
                                  label: Text('Dark'),
                                ),
                              ],
                              selected: {themePreference},
                              onSelectionChanged: (selection) => ref
                                  .read(themeControllerProvider.notifier)
                                  .setTheme(selection.first),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'The choice is saved with SharedPreferences and '
                              'survives a restart.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      SectionHeader('Profile', padding: EdgeInsets.zero),
                      GlassCard(
                        onTap: () =>
                            AppNavigation.push(context, Routes.profile),
                        child: Row(
                          children: [
                            const CircleAvatar(
                              radius: 22,
                              child: Icon(Icons.person_rounded),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    session.username ?? 'Local profile',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall,
                                  ),
                                  Text(
                                    'Local profile, no password stored',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      SectionHeader('Notifications', padding: EdgeInsets.zero),
                      GlassCard(
                        child: Column(
                          children: [
                            Text(
                              'Each category has its own switch and time, so one '
                              'finished activity never silences another.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _NotificationCategory(
                              icon: Icons.checklist_rounded,
                              title: 'Tasks',
                              subtitle: 'Individual task reminders and digest',
                              enabled: data.taskReminders,
                              time: data.taskReminderTime,
                              onEnabled: (value) => ref
                                  .read(settingsRepositoryProvider)
                                  .setReminders(tasks: value),
                              onTime: () => _pickReminderTime(
                                data.taskReminderTime,
                                task: true,
                              ),
                            ),
                            _NotificationCategory(
                              icon: Icons.menu_book_rounded,
                              title: 'Journal',
                              subtitle: 'A prompt for the daily entry',
                              enabled: data.journalReminder,
                              time: data.journalReminderTime,
                              onEnabled: (value) => ref
                                  .read(settingsRepositoryProvider)
                                  .setReminders(journal: value),
                              onTime: () => _pickReminderTime(
                                data.journalReminderTime,
                                journal: true,
                              ),
                            ),
                            _NotificationCategory(
                              icon: Icons.mood_rounded,
                              title: 'Mood',
                              subtitle: 'The daily mood check-in',
                              enabled: data.moodReminder,
                              time: data.moodReminderTime,
                              onEnabled: (value) => ref
                                  .read(settingsRepositoryProvider)
                                  .setReminders(mood: value),
                              onTime: () => _pickReminderTime(
                                data.moodReminderTime,
                                mood: true,
                              ),
                            ),
                            _NotificationCategory(
                              icon: Icons.repeat_rounded,
                              title: 'Habits',
                              subtitle: 'Only on scheduled, non-rest days',
                              enabled: data.habitReminders,
                              time: data.habitReminderTime,
                              onEnabled: (value) => ref
                                  .read(settingsRepositoryProvider)
                                  .setReminders(habits: value),
                              onTime: () => _pickReminderTime(
                                data.habitReminderTime,
                                habit: true,
                              ),
                            ),
                            const Divider(),
                            _SwitchRow(
                              icon: Icons.view_timeline_rounded,
                              title: 'Planner reminders',
                              subtitle: 'Time-block alerts set in the planner',
                              value: data.blockReminders,
                              onChanged: (value) => ref
                                  .read(settingsRepositoryProvider)
                                  .setReminders(blocks: value),
                            ),
                            _SwitchRow(
                              icon: Icons.timer_rounded,
                              title: 'Focus completion',
                              subtitle:
                                  'Alert when a focus or break timer ends',
                              value: data.focusNotifications,
                              onChanged: (value) => ref
                                  .read(settingsRepositoryProvider)
                                  .setReminders(focus: value),
                            ),
                            const Divider(),
                            _NotificationPermissionTile(),
                            _ExactAlarmTile(),
                            const SizedBox(height: AppSpacing.sm),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _rescheduleNotifications,
                                icon: const Icon(
                                  Icons.event_repeat_rounded,
                                  size: 18,
                                ),
                                label: const Text('Reschedule notifications'),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _runningBackground
                                        ? null
                                        : _runBackgroundNow,
                                    icon: _runningBackground
                                        ? const SizedBox(
                                            height: 14,
                                            width: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.sync_rounded,
                                            size: 18,
                                          ),
                                    label: const Text('Run check now'),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _sendTestNotification,
                                    icon: const Icon(
                                      Icons.notifications_active_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Test'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      SectionHeader('Data & backup', padding: EdgeInsets.zero),
                      GlassCard(
                        child: Column(
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.folder_copy_outlined),
                              title: const Text('Data management'),
                              subtitle: const Text(
                                'Backup, restore, storage and Recently Deleted',
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => AppNavigation.push(
                                context,
                                Routes.dataManagement,
                              ),
                            ),
                            const Divider(),
                            const _RecentlyDeletedSettingsTile(),
                            const Divider(),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.restart_alt_rounded,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              title: const Text('Reset statistics'),
                              subtitle: const Text(
                                'Deletes tasks, hours, moods, journal, goals',
                              ),
                              onTap: _confirmResetStatistics,
                            ),
                            const Divider(),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.delete_forever_rounded,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              title: const Text('Reset everything'),
                              subtitle: const Text(
                                'Also clears profile, theme and onboarding',
                              ),
                              onTap: _confirmResetEverything,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      SectionHeader('About', padding: EdgeInsets.zero),
                      GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.trending_up_rounded,
                                  color: context.gtColors.accentGradient.last,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  'GrowTrack 1.0.0',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'All data is stored locally in SQLite on this '
                              'device. There is no server account and no data '
                              'leaves the phone.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _logout,
                                icon: const Icon(
                                  Icons.logout_rounded,
                                  size: 18,
                                ),
                                label: const Text('Log out'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Center(
                        child: Text(
                          'Made for the Android Development final project',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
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

  Future<void> _pickReminderTime(
    String current, {
    bool task = false,
    bool journal = false,
    bool mood = false,
    bool habit = false,
  }) async {
    final parts = current.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 20,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    final repository = ref.read(settingsRepositoryProvider);
    await repository.setReminders(
      time: formatted,
      taskTime: task ? formatted : null,
      journalTime: journal ? formatted : null,
      moodTime: mood ? formatted : null,
      habitTime: habit ? formatted : null,
    );
    if (mounted) await _rescheduleNotifications();
  }

  Future<void> _rescheduleNotifications() async {
    final coordinator = ref.read(notificationCoordinatorProvider);
    await coordinator.sync();
    if (!mounted) return;
    final pending = await ref.read(notificationServiceProvider).pending();
    if (!mounted) return;
    showAppSnackBar(
      context,
      'Notification schedule refreshed (${pending.length} pending).',
    );
  }

  Future<void> _runBackgroundNow() async {
    setState(() => _runningBackground = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await BackgroundService.runReminderNow();
      await ref.read(achievementRepositoryProvider).all();
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Background check complete: achievements synced and reminders sent.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Background check failed: $error')),
      );
    } finally {
      if (mounted) setState(() => _runningBackground = false);
    }
  }

  Future<void> _sendTestNotification() async {
    await ref
        .read(notificationServiceProvider)
        .showReminder(
          title: 'GrowTrack reminder',
          body: 'This is how your daily reminder will look.',
          id: 9001,
        );
    if (!mounted) return;
    showAppSnackBar(context, 'Test notification sent');
  }

  Future<void> _confirmResetStatistics() async {
    final confirmed = await _confirm(
      title: 'Reset statistics?',
      message:
          'Tasks, productivity records, moods, journal entries, daily goals, '
          'habits, long-term goals and achievement unlocks will be deleted. '
          'Your profile and theme stay.',
      action: 'Reset',
    );
    if (!confirmed) return;
    await ref.read(settingsRepositoryProvider).resetStatistics();
    _refreshData();
    if (!mounted) return;
    showAppSnackBar(context, 'Statistics cleared');
  }

  Future<void> _confirmResetEverything() async {
    final confirmed = await _confirm(
      title: 'Reset everything?',
      message:
          'Every record, the local profile, theme and onboarding progress will '
          'be removed. The app returns to first launch.',
      action: 'Erase all data',
    );
    if (!confirmed) return;
    await ref.read(settingsRepositoryProvider).resetEverything();
    if (!mounted) return;
    // The reset removed the stored theme preference and the settings row, so
    // the live controllers must be rebuilt from the cleared stores.
    ref.invalidate(themeControllerProvider);
    ref.invalidate(settingsStreamProvider);
    ref.invalidate(sessionProvider);
    _refreshData();
    await ref.read(sessionProvider.notifier).logout();
  }

  Future<void> _logout() async {
    final confirmed = await _confirm(
      title: 'Log out?',
      message:
          'Your local data stays on this device. You can sign back in with '
          'the same username.',
      action: 'Log out',
    );
    if (!confirmed || !mounted) return;
    await ref.read(sessionProvider.notifier).logout();
  }

  Future<bool> _confirm({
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
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _refreshData() {
    ref.invalidate(productivityDaysProvider);
    ref.invalidate(moodDaysProvider);
    ref.invalidate(achievementsProvider);
    ref.invalidate(dashboardProvider);
  }
}

class _RecentlyDeletedSettingsTile extends ConsumerWidget {
  const _RecentlyDeletedSettingsTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trash = ref.watch(trashProvider);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.delete_outline_rounded),
      title: const Text('Recently deleted'),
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
    );
  }
}

class _NotificationCategory extends StatelessWidget {
  const _NotificationCategory({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.time,
    required this.onEnabled,
    required this.onTime,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final String time;
  final ValueChanged<bool> onEnabled;
  final VoidCallback onTime;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(icon),
          title: Text(title),
          subtitle: Text(subtitle),
          value: enabled,
          onChanged: onEnabled,
        ),
        if (enabled)
          ListTile(
            contentPadding: const EdgeInsets.only(left: 40),
            dense: true,
            leading: const Icon(Icons.schedule_rounded, size: 18),
            title: const Text('Time'),
            trailing: Text(time, style: Theme.of(context).textTheme.titleSmall),
            onTap: onTime,
          ),
      ],
    );
  }
}

class _ExactAlarmTile extends ConsumerWidget {
  const _ExactAlarmTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exact = ref.watch(exactAlarmProvider);
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.alarm_rounded, color: theme.colorScheme.primary),
      title: const Text('Exact alarm access'),
      subtitle: Text(
        exact.when(
          data: (allowed) => allowed ? 'Granted - reminders can fire on time' : 'Not granted - Android may deliver reminders a few minutes late',
          loading: () => 'Checking…',
          error: (error, _) => 'Could not read the system state',
        ),
      ),
      trailing: exact.value == true
          ? Icon(Icons.check_circle_rounded, color: context.gtColors.success)
          : TextButton(
              onPressed: () async {
                await ref
                    .read(notificationServiceProvider)
                    .requestExactAlarmsPermission();
                ref.invalidate(exactAlarmProvider);
              },
              child: const Text('Allow'),
            ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      value: value,
      onChanged: onChanged,
    );
  }
}

class _NotificationPermissionTile extends ConsumerWidget {
  const _NotificationPermissionTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permission = ref.watch(notificationPermissionProvider);
    final theme = Theme.of(context);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        Icons.notifications_outlined,
        color: theme.colorScheme.primary,
      ),
      title: const Text('Notification permission'),
      subtitle: Text(
        permission.when(
          data: (granted) => granted
              ? 'Granted (Android 13+ POST_NOTIFICATIONS)'
              : 'Not granted - reminders will not be visible',
          loading: () => 'Checking…',
          error: (error, _) => 'Could not read the system state',
        ),
      ),
      trailing: permission.value == true
          ? Icon(Icons.check_circle_rounded, color: context.gtColors.success)
          : TextButton(
              onPressed: () async {
                await ref.read(notificationServiceProvider).requestPermission();
                ref.invalidate(notificationPermissionProvider);
              },
              child: const Text('Allow'),
            ),
    );
  }
}

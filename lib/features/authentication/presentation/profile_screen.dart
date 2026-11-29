import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/navigation/app_navigation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/database/app_database.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../achievements/application/achievement_providers.dart';
import '../../settings/application/settings_providers.dart';
import '../application/session_controller.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(settingsStreamProvider);
    final session = ref.watch(sessionProvider);
    final achievements = ref.watch(achievementsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: GrowBackground(
        child: SafeArea(
          top: false,
          child: AsyncStateView<UserSetting>(
            value: profile,
            loadingLabel: 'Loading profile',
            onRetry: () => ref.invalidate(settingsStreamProvider),
            builder: (data) => ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                Center(
                  child: Column(
                    children: [
                      Container(
                        height: 92,
                        width: 92,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: context.gtColors.accentGradient,
                          ),
                        ),
                        child: Text(
                          data.username.isEmpty
                              ? 'G'
                              : data.username[0].toUpperCase(),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        data.username.isEmpty ? 'Grower' : data.username,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const PillLabel(
                        label: 'Local profile',
                        icon: Icons.smartphone_rounded,
                        color: AppPalette.cyan,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Created ${Formatters.dayMonthYear(data.createdAt)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                GlassCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: StatTile(
                          label: 'Current streak',
                          value:
                              '${session.signedIn ? (achievements.value?.streak.current ?? 0) : 0}',
                          icon: Icons.local_fire_department_rounded,
                          accent: context.gtColors.warning,
                        ),
                      ),
                      Expanded(
                        child: StatTile(
                          label: 'Badges',
                          value: '${achievements.value?.unlockedCount ?? 0}',
                          icon: Icons.military_tech_outlined,
                          accent: context.gtColors.accentGradient.first,
                        ),
                      ),
                      Expanded(
                        child: StatTile(
                          label: 'Productive days',
                          value:
                              '${achievements.value?.streak.totalProductiveDays ?? 0}',
                          icon: Icons.check_circle_outline_rounded,
                          accent: context.gtColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader('Account', padding: EdgeInsets.zero),
                GlassCard(
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.badge_outlined),
                        title: const Text('Username'),
                        subtitle: Text(
                          data.username.isEmpty ? 'Not set' : data.username,
                        ),
                        trailing: const Icon(Icons.edit_outlined, size: 18),
                        onTap: () => _editUsername(context, ref, data.username),
                      ),
                      const Divider(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.settings_outlined),
                        title: const Text('Settings'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => AppNavigation.go(context, Routes.settings),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'This profile is stored on this device only. GrowTrack '
                        'has no backend, so no password is collected and this '
                        'is not server authentication.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                OutlinedButton.icon(
                  onPressed: () async {
                    await ref.read(sessionProvider.notifier).logout();
                  },
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Log out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editUsername(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final controller = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit username'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 24,
          decoration: const InputDecoration(
            labelText: 'Username',
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || !context.mounted) return;
    try {
      await ref.read(sessionProvider.notifier).updateUsername(result);
      if (!context.mounted) return;
      showAppSnackBar(context, 'Username updated');
    } catch (error) {
      if (!context.mounted) return;
      showAppSnackBar(context, messageFor(error), isError: true);
    }
  }
}

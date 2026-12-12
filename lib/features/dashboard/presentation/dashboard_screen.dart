import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/navigation/app_navigation.dart';

import '../../../core/providers/clock_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/reveal.dart';
import '../../../shared/widgets/state_views.dart';
import '../../analytics/application/insight_providers.dart';
import '../../authentication/application/session_controller.dart';
import '../application/dashboard_providers.dart';
import 'widgets/dashboard_cards.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static String _greeting(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final session = ref.watch(sessionProvider);
    final snapshot = ref.watch(dashboardProvider);
    final day = ref.watch(todayProvider);
    final hour = DateTime.now().hour;
    // Keep the dashboard readable on tablets and in landscape instead of
    // stretching every card across the full width.
    final horizontalPadding =
        ((MediaQuery.sizeOf(context).width - 900) / 2).clamp(
          0.0,
          double.infinity,
        ) +
        AppSpacing.lg;

    return Scaffold(
      body: GrowBackground(
        intensity: 1.2,
        child: SafeArea(
          bottom: false,
          child: AsyncStateView<DashboardSnapshot>(
            value: snapshot,
            loadingLabel: 'Building your day',
            onRetry: () => ref.invalidate(dashboardProvider),
            builder: (data) => RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(dashboardProvider);
                ref.invalidate(dailyQuoteProvider);
                await ref.read(dashboardProvider.future);
              },
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  AppSpacing.lg,
                  horizontalPadding,
                  AppSpacing.xxl,
                ),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _greeting(hour),
                              style: theme.textTheme.bodySmall,
                            ),
                            Text(
                              session.username ?? 'Grower',
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              Formatters.fullDate(day),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Search everything',
                        onPressed: () =>
                            AppNavigation.push(context, Routes.search),
                        icon: const Icon(Icons.search_rounded),
                      ),
                      _AvatarButton(
                        username: session.username,
                        onTap: () =>
                            AppNavigation.push(context, Routes.profile),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Reveal(child: ProductivityHero(snapshot: data)),
                  const SizedBox(height: AppSpacing.md),
                  Reveal(
                    delay: const Duration(milliseconds: 60),
                    child: StatsRow(snapshot: data),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Reveal(
                    delay: const Duration(milliseconds: 120),
                    child: const TodayPriorities(),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Reveal(
                    delay: const Duration(milliseconds: 180),
                    child: MoodAndGoalsRow(mood: data.mood, goals: data.goals),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SectionHeader(
                    'Quick actions',
                    actionLabel: 'Calendar',
                    onAction: () =>
                        AppNavigation.push(context, Routes.calendar),
                  ),
                  const QuickActions(),
                  const SizedBox(height: AppSpacing.lg),
                  const Reveal(child: QuoteCard()),
                  const SizedBox(height: AppSpacing.lg),
                  SectionHeader(
                    'Insights',
                    actionLabel: 'All analytics',
                    onAction: () =>
                        AppNavigation.push(context, Routes.analytics),
                  ),
                  const _InsightPreview(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AvatarButton extends StatelessWidget {
  const _AvatarButton({required this.username, required this.onTap});

  final String? username;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final initial = (username == null || username!.isEmpty)
        ? 'G'
        : username![0].toUpperCase();
    return Semantics(
      button: true,
      label: 'Open profile',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: Container(
          height: 48,
          width: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: context.gtColors.accentGradient),
          ),
          child: Text(
            initial,
            style: theme.textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _InsightPreview extends ConsumerWidget {
  const _InsightPreview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final insights = ref.watch(insightsProvider);

    return insights.when(
      loading: () => const GlassCard(
        child: SizedBox(
          height: 56,
          child: Center(
            child: SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      ),
      error: (error, _) => GlassCard(
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Insights are unavailable right now.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(insightsProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const GlassCard(
            child: Text('Track a few days to unlock insights.'),
          );
        }
        final insight = items.first;
        return GlassCard(
          onTap: () => AppNavigation.go(context, Routes.analytics),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(insight.title, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      insight.message,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

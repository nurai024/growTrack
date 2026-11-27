import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/progress_ring.dart';
import '../application/pomodoro_controller.dart';

class PomodoroScreen extends ConsumerWidget {
  const PomodoroScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(pomodoroControllerProvider);
    final controller = ref.read(pomodoroControllerProvider.notifier);
    final isFocus = state.phase == PomodoroPhase.focus;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Focus timer'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: GrowBackground(
        intensity: 1.3,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            child: Column(
              children: [
                PillLabel(
                  label: isFocus ? 'Deep work' : 'Recovery',
                  icon: isFocus
                      ? Icons.center_focus_strong_rounded
                      : Icons.local_cafe_rounded,
                  color: isFocus ? AppPalette.purple : AppPalette.cyan,
                ),
                const SizedBox(height: AppSpacing.xl),
                ProgressRing(
                  progress: state.progress,
                  size: 260,
                  strokeWidth: 18,
                  gradientColors: isFocus
                      ? const [AppPalette.purple, AppPalette.blue]
                      : const [AppPalette.cyan, AppPalette.success],
                  duration: const Duration(milliseconds: 350),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        state.clock,
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontSize: 56,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(state.label, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _RoundAction(
                      icon: Icons.refresh_rounded,
                      tooltip: 'Reset timer',
                      onTap: controller.reset,
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    GradientButton(
                      label: state.running ? 'Pause' : 'Start focus',
                      icon: state.running
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      expand: false,
                      onPressed: state.running
                          ? controller.pause
                          : controller.start,
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    _RoundAction(
                      icon: Icons.skip_next_rounded,
                      tooltip: 'Skip phase',
                      onTap: controller.skipPhase,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                GlassCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: StatTile(
                          label: 'Sessions today',
                          value: '${state.completedFocusSessions}',
                          icon: Icons.timer_outlined,
                        ),
                      ),
                      Expanded(
                        child: StatTile(
                          label: 'Focus length',
                          value: '${state.focusLength.inMinutes}m',
                          icon: Icons.center_focus_weak_rounded,
                          accent: AppPalette.cyan,
                        ),
                      ),
                      Expanded(
                        child: StatTile(
                          label: 'Break length',
                          value: '${state.breakLength.inMinutes}m',
                          icon: Icons.local_cafe_outlined,
                          accent: AppPalette.success,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  '25 minutes of focus, 5 minute breaks, and a longer break '
                  'every four sessions. The timer keeps running while you '
                  'navigate other screens.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: theme.colorScheme.surfaceContainerHigh,
        minimumSize: const Size(52, 52),
        shape: const CircleBorder(),
      ),
    );
  }
}

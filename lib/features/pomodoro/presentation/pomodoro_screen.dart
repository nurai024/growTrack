import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/enums.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/progress_ring.dart';
import '../../../shared/widgets/state_views.dart';
import '../../tasks/application/task_providers.dart';
import '../application/pomodoro_controller.dart';

/// Focus timer with persistent sessions. The route stays `/pomodoro` so old
/// deep links keep working, while the UI is now the full Focus workspace.
class PomodoroScreen extends ConsumerStatefulWidget {
  const PomodoroScreen({super.key});

  @override
  ConsumerState<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends ConsumerState<PomodoroScreen>
    with WidgetsBindingObserver {
  int? _selectedTaskId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(focusControllerProvider.notifier).syncClock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(focusControllerProvider);
    final controller = ref.read(focusControllerProvider.notifier);

    ref.listen(focusControllerProvider, (previous, next) {
      if (next.error != null && next.error != previous?.error) {
        showAppSnackBar(context, next.error!, isError: true);
        controller.clearError();
      } else if (next.message != null && next.message != previous?.message) {
        showAppSnackBar(context, next.message!);
        controller.clearMessage();
      }
    });

    return AppPage(
      title: 'Focus',
      subtitle: state.hasSession
          ? 'One block at a time'
          : 'Deep work without the noise',
      onBack: () => context.pop(),
      actions: [
        IconButton(
          tooltip: 'Session lengths',
          onPressed: () => _openSettings(state),
          icon: const Icon(Icons.tune_rounded),
        ),
      ],
      child: state.loading
          ? const LoadingView(label: 'Restoring your focus session')
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                if (state.hasSession)
                  _ActiveSession(
                    state: state,
                    onPause: controller.pause,
                    onResume: controller.resume,
                    onFinish: controller.finishEarly,
                    onCancel: controller.cancel,
                    onDistraction: controller.recordDistraction,
                  )
                else
                  _StartSession(
                    state: state,
                    selectedTaskId: _selectedTaskId,
                    onTaskChanged: (id) => setState(() => _selectedTaskId = id),
                    onStartFocus: () =>
                        controller.startFocus(taskId: _selectedTaskId),
                    onStartBreak: controller.startBreak,
                  ),
                const SizedBox(height: AppSpacing.lg),
                _TodayStats(state: state),
                const SizedBox(height: AppSpacing.lg),
                SectionHeader(
                  'Session history',
                  actionLabel: 'Session lengths',
                  onAction: () => _openSettings(state),
                ),
                _History(state: state),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Focus time is stored separately from manually logged '
                  'productive hours, so the same minutes are never counted '
                  'twice. A running session is restored if the app restarts.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }

  Future<void> _openSettings(FocusViewState state) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _FocusSettingsSheet(state: state),
    );
  }
}

class _ActiveSession extends StatelessWidget {
  const _ActiveSession({
    required this.state,
    required this.onPause,
    required this.onResume,
    required this.onFinish,
    required this.onCancel,
    required this.onDistraction,
  });

  final FocusViewState state;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onFinish;
  final VoidCallback onCancel;
  final VoidCallback onDistraction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final phase = state.phase;
    final isFocus = !phase.isBreak;
    final taskTitle = state.session?.taskId == null
        ? null
        : state.taskTitles[state.session!.taskId];
    final compact = MediaQuery.orientationOf(context) == Orientation.landscape;

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: [
              PillLabel(
                label: phase.label,
                icon: isFocus
                    ? Icons.center_focus_strong_rounded
                    : Icons.local_cafe_rounded,
                color: isFocus ? AppPalette.purple : AppPalette.cyan,
              ),
              if (state.paused)
                const PillLabel(
                  label: 'Paused',
                  icon: Icons.pause_circle_outline_rounded,
                  color: AppPalette.warning,
                ),
              if (taskTitle != null)
                PillLabel(
                  label: taskTitle,
                  icon: Icons.task_alt_rounded,
                  color: theme.colorScheme.secondary,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          ProgressRing(
            progress: state.progress(now),
            size: compact ? 172 : 240,
            strokeWidth: compact ? 14 : 18,
            gradientColors: isFocus
                ? const [AppPalette.purple, AppPalette.blue]
                : const [AppPalette.cyan, AppPalette.success],
            duration: const Duration(milliseconds: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  state.clock(now),
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontSize: compact ? 38 : 52,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${state.elapsedSeconds(now) ~/ 60} min focused',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              _RoundAction(
                icon: state.running
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                tooltip: state.running ? 'Pause session' : 'Resume session',
                onTap: state.busy ? null : (state.running ? onPause : onResume),
              ),
              GradientButton(
                label: 'Finish early',
                icon: Icons.check_rounded,
                expand: false,
                busy: state.busy,
                onPressed: onFinish,
              ),
              _RoundAction(
                icon: Icons.close_rounded,
                tooltip: 'Cancel session',
                onTap: state.busy ? null : onCancel,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (isFocus)
            OutlinedButton.icon(
              onPressed: state.busy ? null : onDistraction,
              icon: const Icon(Icons.notifications_paused_outlined, size: 18),
              label: Text(
                state.session!.interruptions == 0
                    ? 'I got distracted'
                    : '${state.session!.interruptions} distraction'
                          '${state.session!.interruptions == 1 ? '' : 's'} logged',
              ),
            ),
        ],
      ),
    );
  }
}

class _StartSession extends ConsumerWidget {
  const _StartSession({
    required this.state,
    required this.selectedTaskId,
    required this.onTaskChanged,
    required this.onStartFocus,
    required this.onStartBreak,
  });

  final FocusViewState state;
  final int? selectedTaskId;
  final ValueChanged<int?> onTaskChanged;
  final VoidCallback onStartFocus;
  final ValueChanged<FocusPhase> onStartBreak;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tasks = ref.watch(openTasksProvider).value ?? const [];

    return Column(
      children: [
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppPalette.purple.withValues(alpha: 0.2),
              theme.colorScheme.surfaceContainer.withValues(alpha: 0.9),
            ],
          ),
          child: Column(
            children: [
              Icon(
                Icons.center_focus_strong_rounded,
                size: 36,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Ready for deep work?', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${state.focusMinutes} minutes of focus, then a break. '
                'Your session is saved even if the app closes.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.lg),
              DropdownButtonFormField<int?>(
                initialValue: selectedTaskId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Link a task (optional)',
                  prefixIcon: Icon(Icons.link_rounded),
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('No task — just focus'),
                  ),
                  for (final task in tasks)
                    DropdownMenuItem<int?>(
                      value: task.id,
                      child: Text(
                        task.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: state.busy ? null : onTaskChanged,
              ),
              const SizedBox(height: AppSpacing.lg),
              GradientButton(
                label: 'Start focus',
                icon: Icons.play_arrow_rounded,
                busy: state.busy,
                onPressed: onStartFocus,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Need recovery instead?', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: state.busy
                          ? null
                          : () => onStartBreak(FocusPhase.shortBreak),
                      icon: const Icon(Icons.local_cafe_rounded, size: 18),
                      label: Text('${state.shortBreakMinutes}m break'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: state.busy
                          ? null
                          : () => onStartBreak(FocusPhase.longBreak),
                      icon: const Icon(
                        Icons.self_improvement_rounded,
                        size: 18,
                      ),
                      label: Text('${state.longBreakMinutes}m reset'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TodayStats extends StatelessWidget {
  const _TodayStats({required this.state});

  final FocusViewState state;

  @override
  Widget build(BuildContext context) {
    final minutes = state.stats.focusedMinutes;
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    final focusedLabel = hours > 0 ? '${hours}h ${rest}m' : '${minutes}m';

    return GlassCard(
      child: Row(
        children: [
          Expanded(
            child: StatTile(
              label: 'Focused today',
              value: focusedLabel,
              icon: Icons.timer_outlined,
            ),
          ),
          Expanded(
            child: StatTile(
              label: 'Sessions',
              value: '${state.stats.sessions}',
              icon: Icons.check_circle_outline_rounded,
              accent: AppPalette.success,
            ),
          ),
          Expanded(
            child: StatTile(
              label: 'Distractions',
              value: '${state.stats.interruptions}',
              icon: Icons.notifications_off_outlined,
              accent: AppPalette.warning,
            ),
          ),
        ],
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History({required this.state});

  final FocusViewState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (state.history.isEmpty) {
      return const EmptyView(
        icon: Icons.timer_outlined,
        title: 'No completed sessions yet',
        message:
            'Finish a focus block and it will appear here with its length '
            'and any distractions you logged.',
      );
    }
    return Column(
      children: [
        for (final session in state.history)
          GlassCard(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.center_focus_strong_rounded,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.taskTitles[session.taskId] ?? 'Focus session',
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${Formatters.dayMonth(session.startedAt)} · '
                        '${Formatters.time(session.startedAt)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${session.elapsedSeconds ~/ 60}m',
                      style: theme.textTheme.titleSmall,
                    ),
                    if (session.interruptions > 0)
                      Text(
                        '${session.interruptions} distraction'
                        '${session.interruptions == 1 ? '' : 's'}',
                        style: theme.textTheme.labelSmall,
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FocusSettingsSheet extends ConsumerStatefulWidget {
  const _FocusSettingsSheet({required this.state});

  final FocusViewState state;

  @override
  ConsumerState<_FocusSettingsSheet> createState() =>
      _FocusSettingsSheetState();
}

class _FocusSettingsSheetState extends ConsumerState<_FocusSettingsSheet> {
  late int _focus;
  late int _short;
  late int _long;
  late int _every;

  @override
  void initState() {
    super.initState();
    _focus = widget.state.focusMinutes;
    _short = widget.state.shortBreakMinutes;
    _long = widget.state.longBreakMinutes;
    _every = widget.state.longBreakEvery;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Session lengths', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Changes apply to the next session. A running timer keeps its '
            'original length.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          _StepperRow(
            label: 'Focus',
            value: _focus,
            min: 5,
            max: 120,
            step: 5,
            suffix: 'min',
            onChanged: (value) => setState(() => _focus = value),
          ),
          _StepperRow(
            label: 'Short break',
            value: _short,
            min: 1,
            max: 30,
            step: 1,
            suffix: 'min',
            onChanged: (value) => setState(() => _short = value),
          ),
          _StepperRow(
            label: 'Long break',
            value: _long,
            min: 5,
            max: 60,
            step: 5,
            suffix: 'min',
            onChanged: (value) => setState(() => _long = value),
          ),
          _StepperRow(
            label: 'Long break every',
            value: _every,
            min: 2,
            max: 8,
            step: 1,
            suffix: 'sessions',
            onChanged: (value) => setState(() => _every = value),
          ),
          const SizedBox(height: AppSpacing.lg),
          GradientButton(
            label: 'Save session lengths',
            icon: Icons.check_rounded,
            onPressed: () async {
              await ref
                  .read(focusControllerProvider.notifier)
                  .setPreferences(
                    focusMinutes: _focus,
                    shortBreakMinutes: _short,
                    longBreakMinutes: _long,
                    longBreakEvery: _every,
                  );
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.suffix,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;
  final String suffix;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
          IconButton(
            tooltip: 'Decrease $label',
            onPressed: value - step < min
                ? null
                : () => onChanged(value - step),
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          SizedBox(
            width: 88,
            child: Text(
              '$value $suffix',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall,
            ),
          ),
          IconButton(
            tooltip: 'Increase $label',
            onPressed: value + step > max
                ? null
                : () => onChanged(value + step),
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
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
  final VoidCallback? onTap;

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

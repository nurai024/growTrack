import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/reflection_prompts.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/weekly_reflection_providers.dart';
import 'widgets/energy_selector.dart';

class WeeklyReflectionScreen extends ConsumerStatefulWidget {
  const WeeklyReflectionScreen({super.key});

  @override
  ConsumerState<WeeklyReflectionScreen> createState() =>
      _WeeklyReflectionScreenState();
}

class _WeeklyReflectionScreenState
    extends ConsumerState<WeeklyReflectionScreen> {
  late DateTime _week = AppDate.startOfWeek(DateTime.now());

  bool get _isCurrentWeek =>
      AppDate.isSameDay(_week, AppDate.startOfWeek(DateTime.now()));

  void _shiftWeek(int delta) {
    final next = AppDate.addDays(_week, delta * 7);
    if (next.isAfter(AppDate.startOfWeek(DateTime.now()))) return;
    setState(() => _week = next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final week = _week;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly reflection'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        actions: [
          IconButton(
            tooltip: 'Open weekly review',
            onPressed: () =>
                AppNavigation.push(context, Routes.weeklyReview),
            icon: const Icon(Icons.assessment_outlined),
          ),
        ],
      ),
      body: GrowBackground(
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous week',
                        onPressed: () => _shiftWeek(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              'Week of ${Formatters.dayMonth(week)}',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              _isCurrentWeek ? 'This week' : 'Past week',
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next week',
                        onPressed: _isCurrentWeek ? null : () => _shiftWeek(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: AsyncStateView<WeeklyReflection?>(
                  value: ref.watch(weeklyReflectionForWeekProvider(week)),
                  loadingLabel: 'Loading reflection',
                  onRetry: () =>
                      ref.invalidate(weeklyReflectionForWeekProvider(week)),
                  builder: (existing) => _WeeklyReflectionForm(
                    key: ValueKey('weekly-${AppDate.isoDay(week)}'),
                    week: week,
                    existing: existing,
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

class _WeeklyReflectionForm extends ConsumerStatefulWidget {
  const _WeeklyReflectionForm({
    required this.week,
    required this.existing,
    super.key,
  });

  final DateTime week;
  final WeeklyReflection? existing;

  @override
  ConsumerState<_WeeklyReflectionForm> createState() =>
      _WeeklyReflectionFormState();
}

class _WeeklyReflectionFormState
    extends ConsumerState<_WeeklyReflectionForm> {
  final _gratitude = TextEditingController();
  final _learning = TextEditingController();
  final _guided = TextEditingController();
  final _reflection = TextEditingController();
  int _energy = 3;

  String get _prompt => ReflectionPrompts.forWeek(widget.week);

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _gratitude.text = existing?.gratitude ?? '';
    _learning.text = existing?.dailyLearning ?? '';
    _energy = existing?.energyLevel ?? 3;
    _guided.text = existing?.guidedReflection ?? '';
    _reflection.text = existing?.reflection ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(weeklyReflectionEditorControllerProvider.notifier)
          .open(weekStart: widget.week, existing: widget.existing);
    });
  }

  @override
  void dispose() {
    _gratitude.dispose();
    _learning.dispose();
    _guided.dispose();
    _reflection.dispose();
    super.dispose();
  }

  void _sync() {
    final controller = ref.read(
      weeklyReflectionEditorControllerProvider.notifier,
    );
    controller
      ..setGratitude(_gratitude.text)
      ..setDailyLearning(_learning.text)
      ..setEnergyLevel(_energy)
      ..setGuidedReflection(_guided.text)
      ..setReflection(_reflection.text);
  }

  void _usePrompt() {
    final next = _guided.text.trim().isEmpty
        ? '$_prompt\n'
        : '${_guided.text}\n$_prompt\n';
    setState(() {
      _guided.text = next;
      _guided.selection = TextSelection.collapsed(offset: next.length);
    });
    ref
        .read(weeklyReflectionEditorControllerProvider.notifier)
        .setGuidedReflection(next);
  }

  Future<void> _save() async {
    _sync();
    final ok = await ref
        .read(weeklyReflectionEditorControllerProvider.notifier)
        .save();
    if (!mounted) return;
    if (ok) {
      showAppSnackBar(context, 'Weekly reflection saved');
      context.pop();
    } else {
      final error = ref.read(weeklyReflectionEditorControllerProvider).error;
      showAppSnackBar(context, error ?? 'Could not save.', isError: true);
    }
  }

  Future<void> _delete() async {
    final id = widget.existing?.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this reflection?'),
        content: const Text('The weekly reflection will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref
        .read(weeklyReflectionEditorControllerProvider.notifier)
        .delete();
    if (!mounted) return;
    showAppSnackBar(context, 'Reflection deleted');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(weeklyReflectionEditorControllerProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.self_improvement_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'Prompt for this week',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  if (widget.existing != null)
                    IconButton(
                      tooltip: 'Delete reflection',
                      onPressed: _delete,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: theme.colorScheme.error,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(_prompt, style: theme.textTheme.bodyMedium),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _usePrompt,
                  icon: const Icon(Icons.add_comment_outlined, size: 16),
                  label: const Text('Add to reflection'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _field(
          'Highlights of the week',
          _reflection,
          Icons.auto_awesome_outlined,
          lines: 3,
        ),
        _field('Gratitude', _gratitude, Icons.favorite_outline_rounded),
        _field('What I learned', _learning, Icons.lightbulb_outline_rounded),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EnergySelector(
                value: _energy,
                onChanged: (value) {
                  setState(() => _energy = value);
                  ref
                      .read(weeklyReflectionEditorControllerProvider.notifier)
                      .setEnergyLevel(value);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Average energy for the week, stored with this reflection.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _field(
          'Guided reflection',
          _guided,
          Icons.self_improvement_rounded,
          lines: 3,
        ),
        const SizedBox(height: AppSpacing.md),
        GradientButton(
          label: widget.existing == null
              ? 'Save weekly reflection'
              : 'Update weekly reflection',
          icon: Icons.save_outlined,
          busy: state.isSaving,
          onPressed: _save,
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: () => AppNavigation.push(context, Routes.weeklyReview),
          icon: const Icon(Icons.assessment_outlined, size: 18),
          label: const Text('See this week in numbers'),
        ),
      ],
    );
  }

  Widget _field(
    String label,
    TextEditingController controller,
    IconData icon, {
    int lines = 2,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(label, style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: controller,
            minLines: lines,
            maxLines: lines + 4,
            maxLength: 1000,
            decoration: const InputDecoration(counterText: ''),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/providers/di_providers.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../habits/application/habit_providers.dart';
import '../application/long_term_goal_providers.dart';

class LongTermGoalFormScreen extends ConsumerStatefulWidget {
  const LongTermGoalFormScreen({super.key, this.goalId});

  final int? goalId;

  @override
  ConsumerState<LongTermGoalFormScreen> createState() =>
      _LongTermGoalFormScreenState();
}

class _LongTermGoalFormScreenState
    extends ConsumerState<LongTermGoalFormScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final TextEditingController _target = TextEditingController();
  final TextEditingController _unit = TextEditingController();
  final TextEditingController _manualProgress = TextEditingController(
    text: '0',
  );

  GoalCategory _category = GoalCategory.study;
  GoalProgressSource _source = GoalProgressSource.manual;
  DateTime? _deadline;
  int? _habitId;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  bool _initialised = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (widget.goalId == null) {
        setState(() => _loading = false);
        return;
      }
      final goal = await ref
          .read(longTermGoalRepositoryProvider)
          .findById(widget.goalId!);
      if (!mounted) return;
      if (goal == null) {
        setState(() {
          _loading = false;
          _error = 'That goal no longer exists.';
        });
        return;
      }
      if (_initialised) return;
      _initialised = true;
      setState(() {
        _title.text = goal.title;
        _description.text = goal.description;
        _category = goal.category;
        _source = goal.progressSource;
        _deadline = goal.deadline;
        _target.text = goal.targetValue == 0 ? '' : _format(goal.targetValue);
        _unit.text = goal.unit;
        _habitId = goal.linkedHabitId;
        _manualProgress.text = _format(goal.manualProgress);
        _loading = false;
      });
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _target.dispose();
    _unit.dispose();
    _manualProgress.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline ?? AppDate.addDays(AppDate.today(), 90),
      firstDate: AppDate.today(),
      lastDate: AppDate.addDays(AppDate.today(), 365 * 10),
      helpText: 'Choose a deadline',
    );
    if (picked == null) return;
    setState(() => _deadline = picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    final target = _target.text.trim().isEmpty
        ? 0.0
        : double.tryParse(_target.text.replaceAll(',', '.'));
    final manual = _manualProgress.text.trim().isEmpty
        ? 0.0
        : double.tryParse(_manualProgress.text.replaceAll(',', '.'));
    if (target == null || manual == null) {
      setState(() => _error = 'Target and progress must be numbers.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final activeHabits = ref.read(habitCardsProvider).value ?? const [];
    final selectedHabitId =
        activeHabits.any((card) => card.habit.id == _habitId) ? _habitId : null;
    final controller = ref.read(goalActionProvider.notifier);
    final isEdit = widget.goalId != null;
    final ok = isEdit
        ? await controller.update(
            id: widget.goalId!,
            title: _title.text,
            description: _description.text,
            category: _category,
            deadline: _deadline,
            targetValue: target,
            unit: _unit.text,
            source: _source,
            linkedHabitId: _source == GoalProgressSource.habit
                ? selectedHabitId
                : null,
            manualProgress: manual,
          )
        : await controller.create(
                title: _title.text,
                description: _description.text,
                category: _category,
                deadline: _deadline,
                targetValue: target,
                unit: _unit.text,
                source: _source,
                linkedHabitId: _source == GoalProgressSource.habit
                    ? selectedHabitId
                    : null,
                manualProgress: manual,
              ) !=
              null;
    if (!mounted) return;
    if (ok) {
      showAppSnackBar(context, isEdit ? 'Goal updated' : 'Goal created');
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = ref.read(goalActionProvider).error ?? 'Could not save.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final habits = ref.watch(habitCardsProvider).value ?? const [];
    // A linked habit may have been archived since the goal was created. The
    // dropdown can only show active habits, so treat a missing link as unset
    // instead of asserting on an absent value.
    final selectedHabitId = habits.any((card) => card.habit.id == _habitId)
        ? _habitId
        : null;
    if (_loading) {
      return AppPage(
        title: widget.goalId == null ? 'New long-term goal' : 'Edit goal',
        onBack: () => Navigator.of(context).maybePop(),
        child: const LoadingView(),
      );
    }
    return AppPage(
      title: widget.goalId == null ? 'New long-term goal' : 'Edit goal',
      subtitle: 'A direction worth returning to',
      onBack: () => Navigator.of(context).maybePop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          Text('Goal', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _title,
            maxLength: 160,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'e.g. Build a portfolio app',
              counterText: '',
              prefixIcon: Icon(Icons.flag_rounded),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _description,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(
              hintText: 'What does success look like?',
              counterText: '',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Category', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final category in GoalCategory.values)
                ChoiceChip(
                  avatar: Icon(category.icon, size: 16),
                  label: Text(category.label),
                  selected: _category == category,
                  onSelected: (_) => setState(() => _category = category),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: Text('Deadline', style: theme.textTheme.titleMedium),
              ),
              if (_deadline != null)
                IconButton(
                  tooltip: 'Clear deadline',
                  onPressed: () => setState(() => _deadline = null),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              TextButton(
                onPressed: _pickDeadline,
                child: Text(
                  _deadline == null
                      ? 'Optional'
                      : Formatters.dayMonthYear(_deadline!),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Measurable target', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _target,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Target',
                    hintText: 'Optional',
                    prefixIcon: Icon(Icons.flag_outlined),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextField(
                  controller: _unit,
                  maxLength: 16,
                  decoration: const InputDecoration(
                    labelText: 'Unit',
                    hintText: 'pages, hours',
                    counterText: '',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Progress source', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<GoalProgressSource>(
            initialValue: _source,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'How is progress measured?',
              prefixIcon: Icon(Icons.straighten_rounded),
              helperText:
                  'One source only, so the same work is never counted twice.',
            ),
            items: [
              for (final source in GoalProgressSource.values)
                DropdownMenuItem(value: source, child: Text(source.label)),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() => _source = value);
            },
          ),
          if (_source == GoalProgressSource.habit) ...[
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<int>(
              initialValue: selectedHabitId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Habit to track',
                prefixIcon: Icon(Icons.repeat_rounded),
              ),
              items: [
                for (final card in habits)
                  DropdownMenuItem(
                    value: card.habit.id,
                    child: Text(card.habit.title),
                  ),
              ],
              onChanged: (value) => setState(() => _habitId = value),
            ),
            if (_habitId != null && selectedHabitId == null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  'The linked habit was archived or deleted. Choose another '
                  'active habit.',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
          ],
          if (_source == GoalProgressSource.manual) ...[
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _manualProgress,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Starting progress',
                helperText: 'You can update this from the goal screen.',
                prefixIcon: Icon(Icons.trending_up_rounded),
              ),
            ),
          ],
          if (_source != GoalProgressSource.manual) ...[
            const SizedBox(height: AppSpacing.sm),
            GlassCard(
              child: Row(
                children: [
                  Icon(
                    Icons.auto_graph_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      _source == GoalProgressSource.completedTasks
                          ? 'Counts tasks completed after this goal was created.'
                          : _source == GoalProgressSource.habit
                          ? 'Counts daily check-ins that reached the habit target.'
                          : 'Counts completed focus minutes after this goal was created.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          GradientButton(
            label: widget.goalId == null ? 'Create goal' : 'Save changes',
            icon: Icons.check_rounded,
            busy: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  static String _format(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';
}

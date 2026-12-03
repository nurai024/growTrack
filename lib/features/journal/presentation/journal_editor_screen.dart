import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/reflection_prompts.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/journal_providers.dart';
import 'widgets/energy_selector.dart';

class JournalEditorScreen extends ConsumerWidget {
  const JournalEditorScreen({required this.date, super.key});

  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = AppDate.dateOnly(date);
    return Scaffold(
      appBar: AppBar(
        title: Text(Formatters.dayMonthYear(day)),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: GrowBackground(
        child: SafeArea(
          top: false,
          child: AsyncStateView<JournalEntry?>(
            value: ref.watch(journalEntryForDayProvider(day)),
            loadingLabel: 'Loading entry',
            onRetry: () => ref.invalidate(journalEntryForDayProvider(day)),
            builder: (existing) => _JournalForm(
              key: ValueKey('journal-${AppDate.isoDay(day)}'),
              day: day,
              existing: existing,
            ),
          ),
        ),
      ),
    );
  }
}

class _JournalForm extends ConsumerStatefulWidget {
  const _JournalForm({required this.day, required this.existing, super.key});

  final DateTime day;
  final JournalEntry? existing;

  @override
  ConsumerState<_JournalForm> createState() => _JournalFormState();
}

class _JournalFormState extends ConsumerState<_JournalForm> {
  final _bestMoment = TextEditingController();
  final _gratitude = TextEditingController();
  final _dailyLearning = TextEditingController();
  final _thoughts = TextEditingController();
  final _guidedReflection = TextEditingController();
  int _energyLevel = 3;

  String get _prompt => ReflectionPrompts.forDay(widget.day);

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _bestMoment.text = existing?.bestMoment ?? '';
    _gratitude.text = existing?.gratitude ?? '';
    _thoughts.text = existing?.thoughts ?? '';
    // Legacy entries stored learning and reflection in the old columns only.
    _dailyLearning.text = (existing?.dailyLearning.isNotEmpty ?? false)
        ? existing!.dailyLearning
        : (existing?.learned ?? '');
    _energyLevel = existing?.energyLevel ?? 3;
    _guidedReflection.text = (existing?.guidedReflection.isNotEmpty ?? false)
        ? existing!.guidedReflection
        : (existing?.reflection ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(journalEditorControllerProvider.notifier)
          .open(day: widget.day, existing: widget.existing);
    });
  }

  @override
  void dispose() {
    _bestMoment.dispose();
    _gratitude.dispose();
    _dailyLearning.dispose();
    _thoughts.dispose();
    _guidedReflection.dispose();
    super.dispose();
  }

  void _sync() {
    final controller = ref.read(journalEditorControllerProvider.notifier);
    controller
      ..setBestMoment(_bestMoment.text)
      ..setGratitude(_gratitude.text)
      ..setDailyLearning(_dailyLearning.text)
      ..setThoughts(_thoughts.text)
      ..setEnergyLevel(_energyLevel)
      ..setGuidedReflection(_guidedReflection.text);
  }

  void _usePrompt() {
    final text = _guidedReflection.text.trim();
    final next = text.isEmpty ? '$_prompt\n' : '${_guidedReflection.text}\n$_prompt\n';
    setState(() {
      _guidedReflection.text = next;
      _guidedReflection.selection = TextSelection.collapsed(
        offset: next.length,
      );
    });
    ref
        .read(journalEditorControllerProvider.notifier)
        .setGuidedReflection(next);
  }

  Future<void> _save() async {
    _sync();
    final ok = await ref.read(journalEditorControllerProvider.notifier).save();
    if (!mounted) return;
    if (ok) {
      showAppSnackBar(context, 'Entry saved');
      context.pop();
    } else {
      final error = ref.read(journalEditorControllerProvider).error;
      showAppSnackBar(
        context,
        error ?? 'Could not save the entry.',
        isError: true,
      );
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text('The journal entry will be removed permanently.'),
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
    await ref.read(journalEditorControllerProvider.notifier).delete();
    if (!mounted) return;
    showAppSnackBar(context, 'Entry deleted');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(journalEditorControllerProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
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
                    Icons.auto_awesome_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'Daily reflection',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (widget.existing != null)
                    IconButton(
                      tooltip: 'Delete entry',
                      onPressed: _delete,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: theme.colorScheme.error,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Prompt for this day',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(_prompt, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.sm),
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
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EnergySelector(
                value: _energyLevel,
                onChanged: (value) {
                  setState(() => _energyLevel = value);
                  ref
                      .read(journalEditorControllerProvider.notifier)
                      .setEnergyLevel(value);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Energy is stored with the entry, so you can compare how you '
                'felt with what you actually got done.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _PromptField(
          label: 'Best moment of the day',
          hint: 'What made today worth remembering?',
          controller: _bestMoment,
          icon: Icons.star_outline_rounded,
        ),
        _PromptField(
          label: 'Gratitude',
          hint: 'Three things, people or moments you are thankful for',
          controller: _gratitude,
          icon: Icons.favorite_outline_rounded,
        ),
        _PromptField(
          label: 'Daily learning',
          hint: 'One idea, skill or lesson from today',
          controller: _dailyLearning,
          icon: Icons.lightbulb_outline_rounded,
        ),
        _PromptField(
          label: 'Personal thoughts',
          hint: 'Anything on your mind',
          controller: _thoughts,
          icon: Icons.chat_bubble_outline_rounded,
        ),
        _PromptField(
          label: 'Guided reflection',
          hint: 'Answer the prompt above or write freely',
          controller: _guidedReflection,
          icon: Icons.self_improvement_rounded,
          lines: 3,
        ),
        const SizedBox(height: AppSpacing.md),
        GradientButton(
          label: widget.existing == null ? 'Save entry' : 'Update entry',
          icon: Icons.save_outlined,
          busy: state.isSaving,
          onPressed: _save,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Entries are stored on this device only. Saving mirrors your learning '
          'and reflection into the original fields so nothing older is lost.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _PromptField extends StatelessWidget {
  const _PromptField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.icon,
    this.lines = 2,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final IconData icon;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: AppSpacing.xs),
              Text(label, style: theme.textTheme.labelLarge),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: controller,
            minLines: lines,
            maxLines: lines + 4,
            maxLength: 1000,
            decoration: InputDecoration(
              hintText: hint,
              counterText: '',
              alignLabelWithHint: true,
            ),
          ),
        ],
      ),
    );
  }
}

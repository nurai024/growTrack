import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/productivity_repository.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/progress_ring.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/productivity_providers.dart';

class ProductivityScreen extends ConsumerStatefulWidget {
  const ProductivityScreen({super.key});

  @override
  ConsumerState<ProductivityScreen> createState() => _ProductivityScreenState();
}

class _ProductivityScreenState extends ConsumerState<ProductivityScreen> {
  DateTime _selected = AppDate.today();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = ref.watch(productivityDaysProvider);
    final summary = ref.watch(productivitySummaryProvider);

    ProductivityDay? selectedDay;
    for (final day in days.value ?? const <ProductivityDay>[]) {
      if (AppDate.isSameDay(day.date, _selected)) selectedDay = day;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Productivity'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        actions: [
          IconButton(
            tooltip: 'Calendar',
            onPressed: () => context.push('/calendar'),
            icon: const Icon(Icons.calendar_month_rounded),
          ),
        ],
      ),
      body: GrowBackground(
        child: AsyncStateView<List<ProductivityDay>>(
          value: days,
          onRetry: () => ref.invalidate(productivityDaysProvider),
          loadingLabel: 'Loading your history',
          builder: (data) => ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              if (summary.hasValue) _SummaryCard(summary: summary.value!),
              const SizedBox(height: AppSpacing.lg),
              SectionHeader(
                'Log ${AppDate.isSameDay(_selected, AppDate.today()) ? 'today' : Formatters.dayMonth(_selected)}',
                actionLabel: 'Change date',
                onAction: _pickDate,
              ),
              _TrackerForm(
                key: ValueKey('tracker-${AppDate.isoDay(_selected)}'),
                day: _selected,
                existing: selectedDay,
              ),
              const SizedBox(height: AppSpacing.xl),
              SectionHeader('History'),
              if (data.isEmpty)
                const EmptyView(
                  icon: Icons.timelapse_rounded,
                  title: 'No tracked days yet',
                  message:
                      'Save your first entry above. Your percentage is '
                      'calculated as useful ÷ total tracked hours.',
                )
              else
                for (final day in data.reversed.take(30))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: _HistoryTile(
                      day: day,
                      selected: AppDate.isSameDay(day.date, _selected),
                      onTap: () => setState(() => _selected = day.date),
                    ),
                  ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Formula: useful hours ÷ (useful + unproductive hours) × 100',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selected,
      firstDate: DateTime(2020),
      lastDate: AppDate.today(),
      helpText: 'Which day did you track?',
    );
    if (picked == null) return;
    setState(() => _selected = AppDate.dateOnly(picked));
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final ProductivitySummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      child: Column(
        children: [
          Row(
            children: [
              ProgressRing(
                progress: summary.todayPercentage / 100,
                size: 96,
                strokeWidth: 9,
                gradientColors: [summary.level.color, AppPalette.cyan],
                child: Text(
                  '${summary.todayPercentage.toStringAsFixed(0)}%',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Today', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 2),
                    LevelBadge(level: summary.level),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      '${Formatters.hours(summary.usefulHoursToday)} useful hours tracked',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Week average',
                  value: Formatters.percent(summary.weekAverage),
                  icon: Icons.date_range_rounded,
                ),
              ),
              Expanded(
                child: StatTile(
                  label: 'Month average',
                  value: Formatters.percent(summary.monthAverage),
                  icon: Icons.calendar_month_rounded,
                  caption: summary.previousMonthAverage > 0
                      ? '${Formatters.signedPercent(summary.monthGrowth)} vs last month'
                      : null,
                ),
              ),
              Expanded(
                child: StatTile(
                  label: 'Total useful',
                  value: Formatters.hoursShort(summary.totalUsefulHours),
                  icon: Icons.savings_outlined,
                  accent: AppPalette.success,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrackerForm extends ConsumerStatefulWidget {
  const _TrackerForm({required this.day, required this.existing, super.key});

  final DateTime day;
  final ProductivityDay? existing;

  @override
  ConsumerState<_TrackerForm> createState() => _TrackerFormState();
}

class _TrackerFormState extends ConsumerState<_TrackerForm> {
  late final TextEditingController _useful;
  late final TextEditingController _unproductive;
  late final TextEditingController _note;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _useful = TextEditingController(
      text: existing == null ? '' : Formatters.hours(existing.usefulHours),
    );
    _unproductive = TextEditingController(
      text: existing == null
          ? ''
          : Formatters.hours(existing.unproductiveHours),
    );
    _note = TextEditingController(text: existing?.note ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(productivityControllerProvider.notifier).open(
            day: widget.day,
            existing: widget.existing,
          );
    });
  }

  @override
  void dispose() {
    _useful.dispose();
    _unproductive.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final controller = ref.read(productivityControllerProvider.notifier);
    controller
      ..setUseful(double.tryParse(_useful.text.replaceAll(',', '.')) ?? 0)
      ..setUnproductive(
        double.tryParse(_unproductive.text.replaceAll(',', '.')) ?? 0,
      )
      ..setNote(_note.text);
    final saved = await controller.save();
    if (!mounted) return;
    final state = ref.read(productivityControllerProvider);
    if (saved) {
      showAppSnackBar(context, 'Productivity saved');
    } else if (state.error != null) {
      showAppSnackBar(context, state.error!, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(productivityControllerProvider);

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _HourField(
                  controller: _useful,
                  label: 'Useful hours',
                  hint: '0',
                  color: context.gtColors.success,
                  onChanged: (value) => ref
                      .read(productivityControllerProvider.notifier)
                      .setUseful(value),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _HourField(
                  controller: _unproductive,
                  label: 'Unproductive',
                  hint: '0',
                  color: context.gtColors.danger,
                  onChanged: (value) => ref
                      .read(productivityControllerProvider.notifier)
                      .setUnproductive(value),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Text(
                'Projected: ',
                style: theme.textTheme.bodyMedium,
              ),
              Text(
                '${state.percentage.toStringAsFixed(0)}%',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const Spacer(),
              Text(
                '${Formatters.hours(state.totalHours)}h total',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _note,
            maxLength: 120,
            decoration: const InputDecoration(
              hintText: 'Optional note about this day',
              counterText: '',
              prefixIcon: Icon(Icons.notes_rounded),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          GradientButton(
            label: widget.existing == null ? 'Save day' : 'Update day',
            icon: Icons.save_outlined,
            busy: state.isSaving,
            onPressed: _save,
          ),
          if (widget.existing != null) ...[
            const SizedBox(height: AppSpacing.sm),
            TextButton.icon(
              onPressed: () async {
                await ref
                    .read(productivityControllerProvider.notifier)
                    .delete();
                if (!context.mounted) return;
                _useful.clear();
                _unproductive.clear();
                _note.clear();
                showAppSnackBar(context, 'Entry removed');
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Delete this entry'),
            ),
          ],
        ],
      ),
    );
  }
}

class _HourField extends StatelessWidget {
  const _HourField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.color,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final Color color;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              height: 8,
              width: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          decoration: InputDecoration(hintText: hint, suffixText: 'h'),
          onChanged: (value) =>
              onChanged(double.tryParse(value.replaceAll(',', '.')) ?? 0),
        ),
      ],
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.day,
    required this.selected,
    required this.onTap,
  });

  final ProductivityDay day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.gtColors;
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      borderColor:
          selected ? theme.colorScheme.primary : colors.glassBorder,
      child: Row(
        children: [
          SizedBox(
            width: 62,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Formatters.dayMonth(day.date),
                  style: theme.textTheme.labelLarge,
                ),
                Text(
                  Formatters.weekdayShort(day.date),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              child: LinearProgressIndicator(
                value: day.percentage / 100,
                minHeight: 8,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            Formatters.percent(day.percentage),
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            Formatters.hoursShort(day.usefulHours),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

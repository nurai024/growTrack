import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/minute_time.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../data/providers/di_providers.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/habit_providers.dart';

class HabitFormScreen extends ConsumerStatefulWidget {
  const HabitFormScreen({super.key, this.habitId});

  final int? habitId;

  @override
  ConsumerState<HabitFormScreen> createState() => _HabitFormScreenState();
}

class _HabitFormScreenState extends ConsumerState<HabitFormScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final TextEditingController _target = TextEditingController(text: '1');
  final TextEditingController _unit = TextEditingController();

  HabitScheduleKind _schedule = HabitScheduleKind.daily;
  int _weekdays = 127;
  int _restWeekdays = 0;
  HabitKind _kind = HabitKind.checkbox;
  bool _reminder = false;
  int _reminderMinutes = 8 * 60;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  bool _initialised = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (widget.habitId == null) {
        setState(() => _loading = false);
        return;
      }
      final habit = await ref
          .read(habitRepositoryProvider)
          .findById(widget.habitId!);
      if (!mounted) return;
      if (habit == null) {
        setState(() {
          _loading = false;
          _error = 'That habit no longer exists.';
        });
        return;
      }
      if (_initialised) return;
      _initialised = true;
      setState(() {
        _title.text = habit.title;
        _note.text = habit.note;
        _schedule = habit.scheduleKind;
        _weekdays = habit.weekdays;
        _restWeekdays = habit.restWeekdays;
        _kind = habit.kind;
        _target.text = _format(habit.targetValue);
        _unit.text = habit.unit;
        _reminder = habit.reminderEnabled;
        _reminderMinutes = habit.reminderMinutes;
        _loading = false;
      });
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _target.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _reminderMinutes ~/ 60,
        minute: _reminderMinutes % 60,
      ),
      helpText: 'Habit reminder time',
    );
    if (picked == null) return;
    setState(() => _reminderMinutes = picked.hour * 60 + picked.minute);
  }

  Future<void> _save() async {
    if (_saving) return;
    final target = _kind == HabitKind.measurable
        ? double.tryParse(_target.text.replaceAll(',', '.'))
        : 1.0;
    if (target == null) {
      setState(() => _error = 'Enter a numeric target.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final controller = ref.read(habitActionProvider.notifier);
    final isEdit = widget.habitId != null;
    final ok = isEdit
        ? await controller.update(
            id: widget.habitId!,
            title: _title.text,
            note: _note.text,
            scheduleKind: _schedule,
            weekdays: _weekdays,
            restWeekdays: _restWeekdays,
            kind: _kind,
            targetValue: target,
            unit: _unit.text,
            reminderEnabled: _reminder,
            reminderMinutes: _reminderMinutes,
          )
        : await controller.create(
                title: _title.text,
                note: _note.text,
                scheduleKind: _schedule,
                weekdays: _weekdays,
                restWeekdays: _restWeekdays,
                kind: _kind,
                targetValue: target,
                unit: _unit.text,
                reminderEnabled: _reminder,
                reminderMinutes: _reminderMinutes,
              ) !=
              null;
    if (!mounted) return;
    if (ok) {
      showAppSnackBar(context, isEdit ? 'Habit updated' : 'Habit created');
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = ref.read(habitActionProvider).error ?? 'Could not save.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) {
      return AppPage(
        title: widget.habitId == null ? 'New habit' : 'Edit habit',
        onBack: () => Navigator.of(context).maybePop(),
        child: const LoadingView(),
      );
    }
    return AppPage(
      title: widget.habitId == null ? 'New habit' : 'Edit habit',
      subtitle: 'Small, repeatable and honest',
      onBack: () => Navigator.of(context).maybePop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          Text('Name', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _title,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'e.g. Read for 20 minutes',
              counterText: '',
              prefixIcon: Icon(Icons.repeat_rounded),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Schedule', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final kind in HabitScheduleKind.values)
                      ChoiceChip(
                        label: Text(kind.label),
                        selected: _schedule == kind,
                        onSelected: (_) => setState(() {
                          _schedule = kind;
                          if (kind == HabitScheduleKind.daily) {
                            _weekdays = 127;
                          } else if (_weekdays == 0) {
                            _weekdays = 1 << (DateTime.now().weekday - 1);
                          }
                          _restWeekdays &= _weekdays;
                        }),
                      ),
                  ],
                ),
                if (_schedule != HabitScheduleKind.daily) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text('Days', style: theme.textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (var weekday = 1; weekday <= 7; weekday++)
                        FilterChip(
                          label: Text(_weekdayName(weekday)),
                          selected: _weekdays & (1 << (weekday - 1)) != 0,
                          onSelected: (_) => setState(() {
                            _weekdays ^= 1 << (weekday - 1);
                            _restWeekdays &= _weekdays;
                          }),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Text('Rest days (optional)', style: theme.textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  'Rest days never break a streak and never trigger a reminder. '
                  'You can also mark a single day as rest later.',
                  style: theme.textTheme.labelSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (var weekday = 1; weekday <= 7; weekday++)
                      FilterChip(
                        label: Text(_weekdayName(weekday)),
                        selected: _restWeekdays & (1 << (weekday - 1)) != 0,
                        onSelected: _weekdays & (1 << (weekday - 1)) == 0
                            ? null
                            : (_) => setState(
                                () => _restWeekdays ^= 1 << (weekday - 1),
                              ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('How do you complete it?', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<HabitKind>(
            segments: const [
              ButtonSegment(
                value: HabitKind.checkbox,
                icon: Icon(Icons.check_box_outlined),
                label: Text('Check off'),
              ),
              ButtonSegment(
                value: HabitKind.measurable,
                icon: Icon(Icons.straighten_rounded),
                label: Text('Measure'),
              ),
            ],
            selected: {_kind},
            onSelectionChanged: (value) => setState(() => _kind = value.first),
          ),
          if (_kind == HabitKind.measurable) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _target,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Daily target',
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
                      hintText: 'min, pages',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text('Reminder', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          GlassCard(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Remind me'),
                  subtitle: const Text(
                    'Only on scheduled days, never on rest days',
                  ),
                  value: _reminder,
                  onChanged: (value) => setState(() => _reminder = value),
                ),
                if (_reminder)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.schedule_rounded),
                    title: const Text('Reminder time'),
                    trailing: Text(
                      MinuteTime.format(_reminderMinutes),
                      style: theme.textTheme.titleSmall,
                    ),
                    onTap: _pickReminderTime,
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Notes', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _note,
            maxLines: 3,
            maxLength: 300,
            decoration: const InputDecoration(
              hintText: 'Why does this habit matter?',
              counterText: '',
            ),
          ),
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
            label: widget.habitId == null ? 'Create habit' : 'Save changes',
            icon: Icons.check_rounded,
            busy: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  static String _weekdayName(int weekday) =>
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][weekday - 1];

  static String _format(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';
}

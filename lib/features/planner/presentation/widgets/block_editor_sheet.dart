import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/utils/minute_time.dart';
import '../../../../data/database/app_database.dart';
import '../../../../shared/widgets/app_dialogs.dart';
import '../../../../shared/widgets/app_widgets.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../tasks/application/task_providers.dart';
import '../../application/planner_providers.dart';

/// Opens the create/edit sheet for a planner block.
Future<void> showBlockEditor(
  BuildContext context, {
  required DateTime day,
  ScheduleBlock? block,
  int? startMinute,
  String? title,
  int? taskId,
  int? estimatedMinutes,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => BlockEditorSheet(
      day: day,
      block: block,
      startMinute: startMinute,
      initialTitle: title,
      initialTaskId: taskId,
      estimatedMinutes: estimatedMinutes,
    ),
  );
}

class BlockEditorSheet extends ConsumerStatefulWidget {
  const BlockEditorSheet({
    required this.day,
    super.key,
    this.block,
    this.startMinute,
    this.initialTitle,
    this.initialTaskId,
    this.estimatedMinutes,
  });

  final DateTime day;
  final ScheduleBlock? block;
  final int? startMinute;
  final String? initialTitle;
  final int? initialTaskId;
  final int? estimatedMinutes;

  @override
  ConsumerState<BlockEditorSheet> createState() => _BlockEditorSheetState();
}

class _BlockEditorSheetState extends ConsumerState<BlockEditorSheet> {
  late final TextEditingController _title;
  late final TextEditingController _note;
  late int _start;
  late int _end;
  late ScheduleKind _kind;
  late int? _taskId;
  late int _reminder;
  bool _busy = false;
  String? _error;

  static const Map<int, String> _reminderOptions = {
    -1: 'No reminder',
    0: 'At start',
    5: '5 minutes before',
    10: '10 minutes before',
    15: '15 minutes before',
    30: '30 minutes before',
    60: '1 hour before',
  };

  @override
  void initState() {
    super.initState();
    final block = widget.block;
    _title = TextEditingController(
      text: block?.title ?? widget.initialTitle ?? '',
    );
    _note = TextEditingController(text: block?.note ?? '');
    _kind = block?.kind ?? ScheduleKind.task;
    _taskId = block?.taskId ?? widget.initialTaskId;
    _reminder = block?.reminderMinutes ?? -1;
    _start =
        block?.startMinute ??
        widget.startMinute ??
        _defaultStart(DateTime.now());
    final duration =
        widget.estimatedMinutes ??
        (block == null ? 30 : block.endMinute - block.startMinute);
    _end = block?.endMinute ?? (_start + duration).clamp(_start + 5, 1440);
  }

  static int _defaultStart(DateTime now) {
    final rounded = MinuteTime.roundedToQuarter(now.hour * 60 + now.minute);
    return rounded.clamp(7 * 60, 22 * 60);
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool isStart}) async {
    final current = MinuteTime.onDay(widget.day, isStart ? _start : _end);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      helpText: isStart ? 'Block starts at' : 'Block ends at',
    );
    if (picked == null) return;
    final minute = picked.hour * 60 + picked.minute;
    setState(() {
      _error = null;
      if (isStart) {
        final duration = (_end - _start).clamp(5, 1440);
        _start = minute;
        if (_end <= _start) {
          _end = (_start + duration).clamp(_start + 5, 1440);
        }
      } else {
        _end = minute;
      }
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final controller = ref.read(plannerControllerProvider.notifier);
    final block = widget.block;
    final saved = block == null
        ? await controller.addBlock(
            day: widget.day,
            startMinute: _start,
            endMinute: _end,
            title: _title.text,
            kind: _kind,
            taskId: _taskId,
            note: _note.text,
            reminderMinutes: _reminder,
          )
        : await controller.updateBlock(
            id: block.id,
            day: widget.day,
            startMinute: _start,
            endMinute: _end,
            title: _title.text,
            kind: _kind,
            taskId: _taskId,
            note: _note.text,
            reminderMinutes: _reminder,
          );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
      showAppSnackBar(
        context,
        block == null ? 'Block added to your day' : 'Block updated',
      );
    } else {
      setState(() {
        _busy = false;
        _error = ref.read(plannerControllerProvider).error;
      });
    }
  }

  Future<void> _delete() async {
    final block = widget.block;
    if (block == null) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Remove this block?',
      message:
          'The task itself stays in your list. Only the scheduled time is '
          'removed.',
      confirmLabel: 'Remove block',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final saved = await ref
        .read(plannerControllerProvider.notifier)
        .deleteBlock(block.id);
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
      showAppSnackBar(context, 'Block removed');
    } else {
      setState(() {
        _busy = false;
        _error = ref.read(plannerControllerProvider).error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tasks = ref.watch(openTasksProvider).value ?? const [];
    final taskOptions = <DropdownMenuItem<int?>>[
      const DropdownMenuItem<int?>(value: null, child: Text('No linked task')),
      for (final task in tasks)
        DropdownMenuItem<int?>(
          value: task.id,
          child: Text(task.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
    ];
    if (_taskId != null && !tasks.any((task) => task.id == _taskId)) {
      taskOptions.add(
        DropdownMenuItem<int?>(
          value: _taskId,
          child: const Text('Linked task'),
        ),
      );
    }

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
          Text(
            widget.block == null ? 'Plan a block' : 'Edit block',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            AppDate.isSameDay(widget.day, DateTime.now())
                ? 'Today'
                : '${widget.day.day}/${widget.day.month}/${widget.day.year}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _title,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'What is this block for?',
              hintText: 'e.g. Study database normalisation',
              counterText: '',
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final kind in ScheduleKind.values)
                ChoiceChip(
                  avatar: Icon(kind.icon, size: 16),
                  label: Text(kind.label),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() => _kind = kind),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickTime(isStart: true),
                  icon: const Icon(Icons.schedule_rounded, size: 18),
                  label: Text('Start ${MinuteTime.format(_start)}'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickTime(isStart: false),
                  icon: const Icon(Icons.schedule_send_rounded, size: 18),
                  label: Text('End ${MinuteTime.format(_end)}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<int?>(
            initialValue: _taskId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Linked task (optional)',
              prefixIcon: Icon(Icons.link_rounded),
            ),
            items: taskOptions,
            onChanged: (value) => setState(() => _taskId = value),
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<int>(
            initialValue: _reminder,
            decoration: const InputDecoration(
              labelText: 'Reminder',
              prefixIcon: Icon(Icons.notifications_outlined),
            ),
            items: [
              for (final entry in _reminderOptions.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: (value) => setState(() => _reminder = value ?? -1),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _note,
            maxLines: 2,
            maxLength: 200,
            decoration: const InputDecoration(
              hintText: 'Optional note for this block',
              counterText: '',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          GradientButton(
            label: widget.block == null ? 'Add block' : 'Save block',
            icon: Icons.check_rounded,
            busy: _busy,
            onPressed: _save,
          ),
          if (widget.block != null) ...[
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: _busy ? null : _delete,
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Remove block'),
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Reminders are saved with the block. Delivery is wired into the '
            'notification stage so it can respect permissions and time zones.',
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

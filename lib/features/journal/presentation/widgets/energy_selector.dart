import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';

/// Five-level energy picker shared by the daily journal and the weekly
/// reflection. The stored value is always 1..5; the label makes the number
/// meaningful without a legend elsewhere.
class EnergySelector extends StatelessWidget {
  const EnergySelector({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final int value;
  final ValueChanged<int> onChanged;

  static const List<String> labels = [
    'Drained',
    'Low',
    'Steady',
    'Energised',
    'Vibrant',
  ];

  static const List<String> emoji = ['🪫', '🌥️', '🙂', '⚡', '🌟'];

  static int _index(int value) => (value - 1).clamp(0, labels.length - 1);

  static String labelFor(int value) => labels[_index(value)];
  static String emojiFor(int value) => emoji[_index(value)];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.bolt_rounded,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.xs),
            Text('Energy level', style: theme.textTheme.labelLarge),
            const Spacer(),
            Text(
              '${labelFor(value)} ${emojiFor(value)}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            for (var level = 1; level <= labels.length; level++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: Semantics(
                    button: true,
                    selected: level == value,
                    label: 'Energy $level, ${labels[level - 1]}',
                    child: InkWell(
                      onTap: () => onChanged(level),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd,
                          ),
                          color: level == value
                              ? theme.colorScheme.primaryContainer
                              : theme.colorScheme.surfaceContainerHigh,
                          border: Border.all(
                            color: level == value
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Text(
                          emoji[level - 1],
                          style: const TextStyle(fontSize: 18),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';

/// A single option in [showChoiceDialog].
class AppChoice<T> {
  const AppChoice({
    required this.value,
    required this.label,
    this.description,
    this.icon,
  });

  final T value;
  final String label;
  final String? description;
  final IconData? icon;
}

/// Shared confirmation dialog. Destructive actions use the error colour so the
/// consequence is visible before the user taps.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final theme = Theme.of(context);
      return AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancelLabel),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                  )
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

/// Bottom sheet with labelled radio options and an optional description.
/// Used when one action has several meaningful variants, such as editing a
/// single occurrence versus a whole recurring series.
Future<T?> showChoiceDialog<T>(
  BuildContext context, {
  required String title,
  required List<AppChoice<T>> options,
  String? message,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    builder: (context) {
      final theme = Theme.of(context);
      // Scrolls so the options stay reachable in landscape and with large text.
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleLarge),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(message, style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: AppSpacing.md),
            for (final option in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(option.icon ?? Icons.chevron_right_rounded),
                title: Text(option.label),
                subtitle: option.description == null
                    ? null
                    : Text(option.description!),
                onTap: () => Navigator.pop(context, option.value),
              ),
          ],
        ),
      );
    },
  );
}

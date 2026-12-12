import 'package:flutter/material.dart';

/// A one-field dialog that owns its [TextEditingController].
///
/// The controller lives and dies with the dialog route. Disposing a controller
/// in the caller right after `showDialog` returned is unsafe because the field
/// is still painted during the route's closing animation.
class AppTextInputDialog extends StatefulWidget {
  const AppTextInputDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    this.initialValue = '',
    this.labelText,
    this.hintText,
    this.helperText,
    this.suffixText,
    this.maxLength,
    this.numeric = false,
    this.showClear = false,
    this.autofocus = true,
  });

  final String title;
  final String confirmLabel;
  final String initialValue;
  final String? labelText;
  final String? hintText;
  final String? helperText;
  final String? suffixText;
  final int? maxLength;
  final bool numeric;

  /// Adds a "Clear" action that returns an empty string instead of null.
  final bool showClear;
  final bool autofocus;

  @override
  State<AppTextInputDialog> createState() => _AppTextInputDialogState();
}

class _AppTextInputDialogState extends State<AppTextInputDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void initState() {
    super.initState();
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _controller.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: widget.autofocus,
        maxLength: widget.maxLength,
        keyboardType: widget.numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: widget.labelText,
          hintText: widget.hintText,
          helperText: widget.helperText,
          suffixText: widget.suffixText,
          counterText: widget.maxLength == null ? null : '',
        ),
      ),
      actions: [
        if (widget.showClear)
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Clear'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}

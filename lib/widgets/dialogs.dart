import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:production_tracker/domain/entry_rules.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/theme/app_theme.dart';

ShapeBorder get _dialogShape => AppTheme.cardShape();

/// Asks "Are you sure?". Returns true only if the user confirmed.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final s = AppStrings.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: _dialogShape,
      title: Text(title, style: AppText.title),
      content: Text(message, style: AppText.body),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s.cancel)),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: destructive ? AppColors.danger : AppColors.dark),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Asks for a new quantity. Returns it, or null if cancelled.
Future<int?> editQuantityDialog(
  BuildContext context, {
  required String title,
  required int initial,
  String? hint,
}) {
  return showDialog<int>(
    context: context,
    builder: (context) => _EditQuantityDialog(title: title, initial: initial, hint: hint),
  );
}

class _EditQuantityDialog extends StatefulWidget {
  const _EditQuantityDialog({required this.title, required this.initial, this.hint});

  final String title;
  final int initial;
  final String? hint;

  @override
  State<_EditQuantityDialog> createState() => _EditQuantityDialogState();
}

class _EditQuantityDialogState extends State<_EditQuantityDialog> {
  late final _controller = TextEditingController(text: '${widget.initial}');
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = int.tryParse(_controller.text.trim());
    final invalid = validateQuantity(value);
    if (invalid != null) {
      setState(() => _error = AppStrings.of(context).violation(invalid));
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: _dialogShape,
      title: Text(widget.title, style: AppText.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: AppTheme.input(label: s.quantity).copyWith(errorText: _error, errorMaxLines: 3),
            onSubmitted: (_) => _save(),
          ),
          if (widget.hint != null) ...[
            const SizedBox(height: 12),
            Text(widget.hint!, style: AppText.small),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.cancel)),
        TextButton(onPressed: _save, child: Text(s.save)),
      ],
    );
  }
}

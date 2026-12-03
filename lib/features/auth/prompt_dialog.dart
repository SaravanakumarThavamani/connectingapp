import 'package:connectingapp/const/common_text_widget.dart';
import 'package:flutter/material.dart';

/// Shows a one-field dialog. Returns the entered text or null if cancelled.
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  String initial = '',
  String? hint,
  String action = 'Save',
  TextInputType keyboardType = TextInputType.text,
  TextCapitalization capitalization = TextCapitalization.none,
  int maxLines = 1,
  int? maxLength,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _PromptDialog(
      title: title,
      initial: initial,
      hint: hint,
      action: action,
      keyboardType: keyboardType,
      capitalization: capitalization,
      maxLines: maxLines,
      maxLength: maxLength,
    ),
  );
}

class _PromptDialog extends StatefulWidget {
  final String title, initial, action;
  final String? hint;
  final TextInputType keyboardType;
  final TextCapitalization capitalization;
  final int maxLines;
  final int? maxLength;
  const _PromptDialog({
    required this.title,
    required this.initial,
    required this.action,
    required this.keyboardType,
    required this.capitalization,
    required this.maxLines,
    this.maxLength,
    this.hint,
  });

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final _ctrl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final multiline = widget.maxLines > 1;
    return AlertDialog(
      title: AppText(widget.title, size: 18, weight: FontWeight.w700),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: multiline ? TextInputType.multiline : widget.keyboardType,
        textCapitalization: widget.capitalization,
        maxLines: widget.maxLines,
        minLines: multiline ? 3 : 1,
        maxLength: widget.maxLength,
        decoration: InputDecoration(hintText: widget.hint),
        onSubmitted: multiline ? null : (v) => Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          child: Text(widget.action),
        ),
      ],
    );
  }
}

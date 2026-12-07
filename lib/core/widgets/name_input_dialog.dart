import 'package:flutter/material.dart';

/// Result of [showNameInputDialog].
class NameInputResult {
  const NameInputResult(this.name, this.colorValue);
  final String name;
  final int? colorValue;
}

/// Asks for a name, and optionally a colour from [colors].
/// Returns null if the user cancels.
Future<NameInputResult?> showNameInputDialog(
  BuildContext context, {
  required String title,
  required String label,
  String initialName = '',
  String confirmText = 'Save',
  List<int>? colors,
  int? initialColor,
}) {
  return showDialog<NameInputResult>(
    context: context,
    builder: (_) => _NameInputDialog(
      title: title,
      label: label,
      initialName: initialName,
      confirmText: confirmText,
      colors: colors,
      initialColor: initialColor,
    ),
  );
}

class _NameInputDialog extends StatefulWidget {
  const _NameInputDialog({
    required this.title,
    required this.label,
    required this.initialName,
    required this.confirmText,
    this.colors,
    this.initialColor,
  });

  final String title;
  final String label;
  final String initialName;
  final String confirmText;
  final List<int>? colors;
  final int? initialColor;

  @override
  State<_NameInputDialog> createState() => _NameInputDialogState();
}

class _NameInputDialogState extends State<_NameInputDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialName);
  final _formKey = GlobalKey<FormState>();
  int? _color;

  @override
  void initState() {
    super.initState();
    final colors = widget.colors;
    if (colors != null && colors.isNotEmpty) {
      _color = widget.initialColor ?? colors.first;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(NameInputResult(_controller.text.trim(), _color));
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;

    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: widget.label),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Please enter a name';
                if (v.trim().length > 60) return 'Keep it under 60 characters';
                return null;
              },
            ),
            if (colors != null && colors.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text('Colour'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in colors)
                    GestureDetector(
                      onTap: () => setState(() => _color = c),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _color == c ? Colors.black87 : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: _color == c ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(88, 40)),
          onPressed: _submit,
          child: Text(widget.confirmText),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

Future<T> runWithProgress<T>(
  BuildContext context,
  String initialMessage,
  Future<T> Function(ValueNotifier<String> message) task,
) async {
  final message = ValueNotifier<String>(initialMessage);
  final navigator = Navigator.of(context, rootNavigator: true);

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Expanded(
              child: ValueListenableBuilder<String>(
                valueListenable: message,
                builder: (context, value, child) => Text(value),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  try {
    return await task(message);
  } finally {
    navigator.pop();
  }
}

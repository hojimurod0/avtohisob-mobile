import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import './top_toast.dart';
export 'kit_buttons.dart';
export 'kit_layout.dart';
export 'kit_feedback.dart';
export 'kit_inputs.dart';

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final c = context.colors;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      content: Text(message, style: TextStyle(fontSize: 15, color: c.muted, height: 1.4)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Yo‘q', style: TextStyle(fontSize: 15, color: c.ink)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: destructive ? c.badge : c.accent),
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Qisqa xabar — ekran tepasidan tushadi ([TopToast]). Overlay bo'lmasa (testlarda) — oddiy SnackBar.
void showMessage(ScaffoldMessengerState messenger, String text, {bool error = false}) {
  // Xabar 3 soniyada yo'qoladi.
  const duration = Duration(seconds: 3);
  if (TopToast.show(text, error: error, duration: duration)) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text, style: error ? TextStyle(color: messenger.context.colors.onBad) : null),
        duration: duration,
        backgroundColor: error ? messenger.context.colors.bad : null,
      ),
    );
}

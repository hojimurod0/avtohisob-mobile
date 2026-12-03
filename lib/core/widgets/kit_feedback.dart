import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'kit.dart';

/// Rangli xabar qatori (sariq, qizg'ish yoki yashil).
enum Tone { ok, warn, bad }

class ToneBanner extends StatelessWidget {
  const ToneBanner({super.key, required this.text, required this.tone, this.icon, this.onTap, this.trailing});

  final String text;
  final Tone tone;
  final IconData? icon;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, ink) = switch (tone) {
      Tone.ok => (c.okBg, c.okInk),
      Tone.warn => (c.warnBg, c.warnInk),
      Tone.bad => (c.badBg, c.badInk),
    };
    return Panel(
      color: bg,
      border: false,
      radius: 18,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, color: ink, size: 22), const SizedBox(width: 12)],
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
            ),
          ),
          ?trailing,
          if (onTap != null && trailing == null) Icon(Icons.chevron_right_rounded, color: ink, size: 20),
        ],
      ),
    );
  }
}

/// Muvaffaqiyat ekrani: katta belgi, sarlavha, matn va tafsilotlar.
class SuccessBody extends StatelessWidget {
  const SuccessBody({super.key, required this.title, required this.message, required this.rows, this.footer});

  final String title;
  final Widget message;
  final List<(String, String)> rows;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
      child: Column(
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
            child: Icon(Icons.check_rounded, size: 64, color: c.onAccent),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.6),
          ),
          const SizedBox(height: 18),
          DefaultTextStyle.merge(textAlign: TextAlign.center, child: message),
          const SizedBox(height: 26),
          KeyValueList(rows: rows),
          if (footer != null) ...[const SizedBox(height: 18), footer!],
        ],
      ),
    );
  }
}

class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.icon, required this.title, this.message, this.action});

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: c.icon.withValues(alpha: 0.6)),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: c.muted, height: 1.4),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

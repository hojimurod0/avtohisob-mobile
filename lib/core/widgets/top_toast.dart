import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Ilovaning asosiy navigatori — xabarlar (toast) shu navigatorning overlay qatlamida chiqadi.
final appNavigatorKey = GlobalKey<NavigatorState>();

/// Ekran tepasidan tushadigan qisqa xabar (SnackBar o'rniga). Yangisi chiqsa eskisi yopiladi.
/// Yuqoriga surilsa yoki bosilsa yopiladi.
abstract final class TopToast {
  static OverlayEntry? _entry;
  static GlobalKey<_ToastViewState>? _key;

  /// Overlay topilmasa (masalan, testlarda) false qaytaradi.
  static bool show(String text, {bool error = false, Duration duration = const Duration(milliseconds: 2800)}) {
    final overlay = appNavigatorKey.currentState?.overlay;
    if (overlay == null) return false;
    hide(animate: false);
    final key = GlobalKey<_ToastViewState>();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ToastView(
        key: key,
        text: text,
        error: error,
        duration: duration,
        onClosed: () {
          if (_entry == entry) {
            _entry = null;
            _key = null;
          }
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _entry = entry;
    _key = key;
    overlay.insert(entry);
    return true;
  }

  static void hide({bool animate = true}) {
    final entry = _entry;
    if (entry == null) return;
    if (animate && _key?.currentState != null) {
      _key!.currentState!.close();
      return;
    }
    _entry = null;
    _key = null;
    if (entry.mounted) entry.remove();
  }
}

class _ToastView extends StatefulWidget {
  const _ToastView({super.key, required this.text, required this.error, required this.duration, required this.onClosed});

  final String text;
  final bool error;
  final Duration duration;
  final VoidCallback onClosed;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  Timer? _timer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _timer = Timer(widget.duration, close);
  }

  Future<void> close() async {
    if (_closing || !mounted) return;
    _closing = true;
    _timer?.cancel();
    await _c.reverse();
    widget.onClosed();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = widget.error ? const Color(0xFF9A3608) : c.card;
    final fg = widget.error ? Colors.white : c.ink;
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SlideTransition(
              position: Tween(begin: const Offset(0, -1.4), end: Offset.zero).animate(curve),
              child: FadeTransition(
                opacity: curve,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: GestureDetector(
                    onTap: close,
                    onVerticalDragEnd: (d) {
                      if ((d.primaryVelocity ?? 0) < 0) close();
                    },
                    child: Material(
                      color: bg,
                      elevation: 0,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: widget.error ? Colors.transparent : c.line),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.14),
                              blurRadius: 22,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Icon(
                              widget.error ? Icons.error_outline_rounded : Icons.check_circle_rounded,
                              color: widget.error ? Colors.white : c.accent,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                widget.text,
                                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: fg, height: 1.3),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

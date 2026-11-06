import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../theme/app_theme.dart';
import '../../features/notifications/presentation/bloc/notifications_cubit.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';

/// Bildirishnomalar tugmasi (barcha sahifalar uchun yagona, o'qilmaganlar soni bilan).
class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final unread = context.select<NotificationsCubit, int>((b) => b.state.unread);

    return Semantics(
      label: 'Bildirishnomalar ($unread ta yangi)',
      button: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? c.card : Colors.white,
              border: Border.all(color: c.line.withValues(alpha: isDark ? 0.6 : 0.9)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              tooltip: 'Bildirishnomalar',
              iconSize: 21,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              padding: const EdgeInsets.all(9),
              style: IconButton.styleFrom(foregroundColor: unread > 0 ? c.accent : c.ink, backgroundColor: Colors.transparent),
              onPressed: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
              },
              icon: Icon(unread > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded),
            ),
          ),
          if (unread > 0)
            Positioned(
              top: -2,
              right: -2,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: c.badge,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isDark ? c.card : Colors.white, width: 1.5),
                    boxShadow: [BoxShadow(color: c.badge.withValues(alpha: 0.4), blurRadius: 4, offset: const Offset(0, 1))],
                  ),
                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                  alignment: Alignment.center,
                  child: Text(
                    unread > 99 ? '99+' : '$unread',
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, height: 1.0),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Sozlamalar tugmasi (barcha sahifalar uchun).
class SettingsIconButton extends StatelessWidget {
  const SettingsIconButton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      label: 'Sozlamalar',
      button: true,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? c.card : Colors.white,
          border: Border.all(color: c.line.withValues(alpha: isDark ? 0.6 : 0.9)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: IconButton(
          tooltip: 'Sozlamalar',
          iconSize: 21,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          padding: const EdgeInsets.all(9),
          style: IconButton.styleFrom(foregroundColor: c.ink, backgroundColor: Colors.transparent),
          onPressed: () {
            HapticFeedback.selectionClick();
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
          },
          icon: const Icon(Icons.settings_outlined),
        ),
      ),
    );
  }
}

/// Mavzu almashtirish tugmasi (Kunduzgi / Qorong'i rejim).
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      label: isDark ? 'Yorug‘ rejim' : 'Qorong‘i rejim',
      button: true,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? c.card : Colors.white,
          border: Border.all(color: c.line.withValues(alpha: isDark ? 0.6 : 0.9)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: IconButton(
          tooltip: isDark ? 'Yorug‘ rejimga o‘tish' : 'Qorong‘i rejimga o‘tish',
          iconSize: 21,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          padding: const EdgeInsets.all(9),
          style: IconButton.styleFrom(foregroundColor: isDark ? const Color(0xFFFBBF24) : c.ink, backgroundColor: Colors.transparent),
          onPressed: () {
            HapticFeedback.selectionClick();
            updateThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
          },
          icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
        ),
      ),
    );
  }
}

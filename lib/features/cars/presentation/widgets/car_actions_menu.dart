import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Mashina amallari (uch nuqta): "Tahrirlash" va "O'chirish"; ro'yxat kartasida ombordagi mashinaga "Sotish" ham
/// (vebdagidek — menyuda "Sotish" tabi yo'q). Ro'yxatda ham, mashina sahifasida ham bir xil ko'rinish, kun/tun rejimiga mos.
class CarActionsMenu extends StatelessWidget {
  const CarActionsMenu({super.key, required this.onEdit, this.onDelete, this.onSell, this.color});

  final VoidCallback onEdit;
  /// Berilmasa (xodim) — "O'chirish" bandi yo'q.
  final VoidCallback? onDelete;

  /// Berilsa — birinchi band "Sotish" (mashina sahifasida katta tugma bor, u yerda berilmaydi).
  final VoidCallback? onSell;

  /// Uch nuqta belgisi rangi (bo'lmasa — mavzudagi belgi rangi).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    PopupMenuItem<VoidCallback> item(VoidCallback action, IconData icon, String label, Color tint) => PopupMenuItem(
      value: action,
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Icon(icon, size: 19, color: tint),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: tint == c.bad ? c.bad : c.ink),
            ),
          ),
        ],
      ),
    );

    return PopupMenuButton<VoidCallback>(
      tooltip: 'Amallar',
      icon: Icon(Icons.more_vert_rounded, size: 22, color: color ?? c.icon),
      padding: EdgeInsets.zero,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 4),
      constraints: const BoxConstraints(minWidth: 170, maxWidth: 200),
      color: c.card,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.line),
      ),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (onSell case final sell?) item(sell, Icons.sell_outlined, 'Sotish', c.icon),
        item(onEdit, Icons.edit_outlined, 'Tahrirlash', c.icon),
        if (onDelete case final delete?) item(delete, Icons.delete_outline_rounded, 'O‘chirish', c.bad),
      ],
    );
  }
}

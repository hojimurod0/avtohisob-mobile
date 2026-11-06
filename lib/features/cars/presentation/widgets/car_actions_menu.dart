import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Mashina amallari (uch nuqta): faqat "Tahrirlash" va "O'chirish".
/// Ro'yxatdagi kartada ham, mashina sahifasida ham bir xil — ixcham, belgili, kun/tun rejimiga mos.
class CarActionsMenu extends StatelessWidget {
  const CarActionsMenu({super.key, required this.onEdit, required this.onDelete, this.color});

  final VoidCallback onEdit;
  final VoidCallback onDelete;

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
          Text(
            label,
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: tint == c.bad ? c.bad : c.ink),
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
        item(onEdit, Icons.edit_outlined, 'Tahrirlash', c.icon),
        item(onDelete, Icons.delete_outline_rounded, 'O‘chirish', c.bad),
      ],
    );
  }
}

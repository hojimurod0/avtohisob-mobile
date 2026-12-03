import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';

/// Mijozlar bo'limi kartasi (saytdagidek): nomi, soni va asosiy summa. Bosilsa — shu ro'yxat ochiladi.
class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, 
    required this.selected,
    required this.icon,
    required this.label,
    required this.badge,
    required this.line,
    required this.tone,
    required this.toneBg,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final int badge;
  final String line;
  final Color tone;
  final Color toneBg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? toneBg : c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? tone : c.line, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: selected ? c.card : toneBg, borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 19, color: tone),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.ink),
                            ),
                          ),
                          if (badge > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: label == 'Qarzdorlar' ? c.badge : c.track,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '$badge',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: label == 'Qarzdorlar' ? c.onBadge : c.muted,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          line,
                          maxLines: 1,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

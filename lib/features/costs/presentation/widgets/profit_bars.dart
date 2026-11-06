import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/logic/costs.dart';

/// Juda qisqa summa ustun ustida: 3000 → "3k", 1516 → "1.5k", 758 → "758".
String shortAmount(int v) {
  final a = v.abs();
  final sign = v < 0 ? '−' : '+';
  if (a >= 1000) return '$sign${(a / 100).round() / 10}k'.replaceAll('.0k', 'k');
  return '$sign$a';
}

const _monthsShort = ['Yan', 'Fev', 'Mar', 'Apr', 'May', 'Iyn', 'Iyl', 'Avg', 'Sen', 'Okt', 'Noy', 'Dek'];

/// Sodda ustunli diagramma: har oy foydasi. Ustida summa, ostida oy nomi; yashil — foyda, qizil — zarar.
/// Ustunni bosish — o'sha oy hisoboti ([onPick]).
class ProfitBars extends StatelessWidget {
  const ProfitBars({super.key, required this.items, this.selected, this.onPick, this.height = 150});

  final List<MonthProfit> items;

  /// Ajratib ko'rsatiladigan oy (oy rejimida).
  final ProfitPeriod? selected;
  final ValueChanged<ProfitPeriod>? onPick;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final max = items.fold<int>(1, (m, i) => i.profit.abs() > m ? i.profit.abs() : m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _Legend(color: c.okInk, label: 'Foyda'),
            const SizedBox(width: 14),
            _Legend(color: c.bad, label: 'Zarar'),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: height + 64,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final item in items)
                Expanded(
                  child: _Bar(
                    item: item,
                    fraction: item.profit == 0 ? 0 : item.profit.abs() / max,
                    barHeight: height,
                    active: selected == item.period,
                    onTap: onPick == null ? null : () => onPick!(item.period),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.item, required this.fraction, required this.barHeight, required this.active, this.onTap});

  final MonthProfit item;
  final double fraction;
  final double barHeight;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final negative = item.profit < 0;
    final color = negative ? c.bad : c.okInk;
    return Semantics(
      button: onTap != null,
      label: '${_monthsShort[item.month - 1]} ${item.year}: ${negative ? 'zarar' : 'foyda'} ${item.profit.abs()}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: active ? c.accent.withValues(alpha: 0.08) : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              // Ustun balandligi bo'sh joyga moslanadi: yozuvlar kattalashsa ham sig'adi.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final maxBar = (box.maxHeight - 20).clamp(4.0, barHeight);
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            item.profit == 0 ? '—' : shortAmount(item.profit),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: item.profit == 0 ? c.muted : color),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          width: 18,
                          height: fraction == 0 ? 2 : (maxBar * fraction).clamp(4.0, maxBar),
                          decoration: BoxDecoration(color: fraction == 0 ? c.line : color, borderRadius: BorderRadius.circular(5)),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _monthsShort[item.month - 1],
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                    color: active ? c.accent : c.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 6),
      Text(label, style: TextStyle(fontSize: 12.5, color: context.colors.muted)),
    ],
  );
}

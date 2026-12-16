import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../../../reports/domain/entities/profit_report.dart';
import '../../domain/logic/costs.dart';
import '../bloc/profit_cubit.dart';

/// Oy / Yil / Hammasi va oldingi-keyingi davr.
class PeriodBar extends StatelessWidget {
  const PeriodBar({super.key, required this.period, required this.now});

  final ProfitPeriod period;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cubit = context.read<ProfitCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final (mode, label) in const [(ProfitMode.month, 'Oy'), (ProfitMode.year, 'Yil'), (ProfitMode.all, 'Hammasi')]) ...[
              if (mode != ProfitMode.month) const SizedBox(width: 8),
              Expanded(
                child: ChoiceButton(label: label, height: 42, selected: period.mode == mode, onTap: () => cubit.setMode(mode)),
              ),
            ],
          ],
        ),
        if (period.mode != ProfitMode.all) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton(tooltip: 'Oldingi', onPressed: () => cubit.shift(-1), icon: const Icon(Icons.chevron_left_rounded)),
              Expanded(
                child: Text(
                  period.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.ink),
                ),
              ),
              IconButton(
                tooltip: 'Keyingi',
                onPressed: period.isBefore(now) ? () => cubit.shift(1) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Davr jami (vebdagi /foyda bilan bir xil, serverdan — BL-01): 1. Olingan narxi, 2. Xarajatlar (mashinaga + umumiy),
/// 3. Sotilgan narxi, 4. Sof foyda (umumiy xarajatlar ayrilgan, bekor qilingandan ushlab qolingan qo'shilgan).
/// [onTap] berilsa — pastida "Sotilgan mashinalar ›" (butun karta bosiladi).
class ProfitSummaryCard extends StatelessWidget {
  const ProfitSummaryCard({super.key, required this.figures, required this.period, this.onTap});

  final ProfitFigures figures;
  final ProfitPeriod period;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final f = figures;
    final overhead = f.overheads;
    final net = f.netProfit;
    final loss = net < 0;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              '${period.label} · ${f.knownCount} ta mashina sotildi',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted),
            ),
          ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            // Umumiy xarajat izohi (2 qator) bo'lsa — kartalar biroz balandroq.
            childAspectRatio: overhead > 0 ? 1.3 : 1.55,
            children: [
              StepTile(step: 1, label: 'Olingan narxi', value: f.purchase, color: c.ink),
              StepTile(
                step: 2,
                // Telefonda karta yarim kenglikda — sarlavha qisqa, izoh ikki qatorda (kesilmasin).
                label: 'Xarajatlar',
                value: f.expensesTotal,
                color: c.warnInk,
                note: overhead > 0 ? 'mashinaga ${formatMoney(f.carExpenses)}\numumiy ${formatMoney(overhead)}' : null,
              ),
              StepTile(step: 3, label: 'Sotilgan narxi', value: f.knownRevenue, color: c.ink),
              StepTile(
                step: 4,
                label: loss ? 'Zarar' : 'Foyda',
                value: net,
                color: loss ? c.badInk : c.okInk,
                background: loss ? c.badBg : c.okBg,
              ),
            ],
          ),
          if (onTap != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.directions_car_outlined, size: 18, color: c.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sotilgan mashinalar · ${f.salesCount} ta',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: c.accent),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.accent),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class SumRow extends StatelessWidget {
  const SumRow({super.key, required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink),
            ),
          ),
          Text(
            formatMoney(value),
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

/// "Qanday hisoblanadi?": qisqa izohlar sahifa oxirida.
class HowItWorks extends StatelessWidget {
  const HowItWorks({super.key, required this.legacyCount});

  final int legacyCount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: c.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 13, color: c.muted, height: 1.4)),
          ),
        ],
      ),
    );
    return Panel(
      color: c.track,
      border: false,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Qanday hisoblanadi?',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink),
          ),
          line(Icons.calculate_outlined, 'Foyda = sotilgan narxi − olingan narxi − xarajatlar (mashinaga va umumiy).'),
          line(Icons.cloud_done_outlined, 'Raqamlar serverda hisoblanadi — saytda ham xuddi shunday.'),
          line(Icons.build_outlined, 'Xarajat (ta‘mir, hujjat...) mashina sahifasida qo‘shiladi va mashina sotilgan oyda hisobga kiradi.'),
          if (legacyCount > 0) line(Icons.history_rounded, '$legacyCount ta avvalgi (ilovadan oldin sotilgan) mashina hisobga kirmaydi.'),
        ],
      ),
    );
  }
}

class Subtitle extends StatelessWidget {
  const Subtitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: TextStyle(fontSize: 13.5, color: context.colors.muted));
}

/// Foyda hisobining bir bosqichi: raqam, nom va summa (saytdagi plitkalar kabi).
class StepTile extends StatelessWidget {
  const StepTile({
    super.key,
    required this.step,
    required this.label,
    required this.value,
    required this.color,
    this.background,
    this.note,
  });

  /// Summa ostidagi kichik izoh (masalan, "mashinaga $580 · umumiy $400").
  final String? note;

  final int step;
  final String label;
  final int value;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background ?? c.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: background != null ? color.withValues(alpha: 0.35) : c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '$step.',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink),
                ),
              ),
            ],
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatMoney(value),
              maxLines: 1,
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: color, fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
          if (note != null)
            Text(
              note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, height: 1.25, color: c.muted),
            ),
        ],
      ),
    );
  }
}

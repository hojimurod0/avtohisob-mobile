import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/date_sheet.dart';
import '../../../../core/widgets/kit.dart';
import '../../domain/entities/overhead.dart';
import '../../../reports/domain/entities/profit_report.dart';
import '../../domain/logic/costs.dart';
import '../bloc/profit_cubit.dart';
import 'profit_widgets.dart';

/// Umumiy xarajatlar (serverda, saytdagi bilan bir xil): tanlangan davrdagi yozuvlar, qo'shish, o'chirish
/// va sof foyda. Jami summalar — davr hisobotidan ([figures], serverda hisoblangan, BL-01).
class OverheadPanel extends StatelessWidget {
  const OverheadPanel({super.key, required this.items, required this.period, required this.figures});

  final List<Overhead> items;
  final ProfitPeriod period;
  final ProfitFigures figures;

  Future<void> _add(BuildContext context) async {
    final cubit = context.read<ProfitCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final result = await showModalBottomSheet<OverheadDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AddOverheadSheet(),
    );
    if (result == null) return;
    final error = await cubit.addOverhead(category: result.category, amount: result.amount, date: result.date, note: result.note);
    showMessage(messenger, error ?? 'Xarajat qo‘shildi', error: error != null);
  }

  Future<void> _remove(BuildContext context, Overhead o) async {
    final cubit = context.read<ProfitCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final error = await cubit.removeOverhead(o.id);
    showMessage(messenger, error ?? 'Xarajat o‘chirildi', error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = [
      for (final o in items)
        if (period.contains(o.date)) o,
    ];
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: SectionTitle('Umumiy xarajatlar', size: 16)),
              TextButton.icon(onPressed: () => _add(context), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Qo‘shish')),
            ],
          ),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'Bu davrda yo‘q. Ijara, oylik maosh, reklama va h.k. qo‘shing — foyda shundan kamayadi.',
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
            ),
          for (final o in shown)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.divider)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          o.category,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink),
                        ),
                        Text(
                          o.note.isEmpty ? formatDate(o.date) : '${formatDate(o.date)} · ${o.note}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  Text(formatMoney(o.amount), style: TextStyle(fontSize: 14, color: c.muted)),
                  IconButton(
                    tooltip: 'O‘chirish',
                    icon: Icon(Icons.close_rounded, size: 18, color: c.icon),
                    onPressed: () => _remove(context, o),
                  ),
                ],
              ),
            ),
          if (shown.isNotEmpty || figures.overheads != 0) ...[
            const SizedBox(height: 8),
            SumRow(label: 'Mashinalar foydasi', value: figures.grossProfit),
            SumRow(label: 'Umumiy xarajat', value: -figures.overheads),
            if (figures.cancelKept != 0) SumRow(label: 'Bekor qilingandan ushlab qolingan', value: figures.cancelKept),
            SumRow(label: 'Sof foyda', value: figures.netProfit),
          ],
        ],
      ),
    );
  }
}

class OverheadDraft {
  const OverheadDraft({required this.category, required this.amount, required this.date, required this.note});

  final String category;
  final int amount;
  final DateTime date;
  final String note;
}

class AddOverheadSheet extends StatefulWidget {
  const AddOverheadSheet({super.key});

  @override
  State<AddOverheadSheet> createState() => _AddOverheadSheetState();
}

class _AddOverheadSheetState extends State<AddOverheadSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  var _category = overheadCategories.first;
  var _date = today();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await pickDate(context, title: 'Xarajat sanasi', initial: _date, first: DateTime(2015), last: today());
    if (d != null && mounted) setState(() => _date = d);
  }

  void _save() {
    final amount = parseMoney(_amount.text);
    if (amount <= 0) return;
    Navigator.pop(context, OverheadDraft(category: _category, amount: amount, date: _date, note: _note.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Umumiy xarajat qo‘shish', size: 17),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in overheadCategories)
                ChoiceChip(label: Text(name), selected: _category == name, onSelected: (_) => setState(() => _category = name)),
            ],
          ),
          const SizedBox(height: 14),
          LabeledField(label: 'Summa', controller: _amount, money: true, hint: '0'),
          const SizedBox(height: 12),
          LabeledField(label: 'Izoh (ixtiyoriy)', controller: _note, hint: 'Masalan: noyabr oyi uchun', maxLength: 200),
          const SizedBox(height: 4),
          InkWell(
            onTap: _pickDate,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Sana', style: TextStyle(fontSize: 15, color: c.muted)),
                  ),
                  Text(
                    formatDate(_date),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.calendar_today_rounded, size: 16, color: c.icon),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          BigButton(label: 'Saqlash', icon: Icons.check_rounded, onPressed: _save),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/date_sheet.dart';
import '../../../../core/widgets/kit.dart';
import '../../domain/logic/costs.dart';

/// Kiritilgan xarajat: nomi, summasi va sanasi.
typedef ExpenseInput = ({String title, int amount, DateTime date});

Future<T?> _sheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 640),
  builder: (_) => child,
);

/// Mashinaga xarajat: tez tanlanadigan nomlar (Ta'mir, Ehtiyot qism...), summa va sana.
/// Xarajat faqat mashina sahifasida qo'shiladi.
Future<ExpenseInput?> showCarExpenseSheet(BuildContext context) => _sheet(context, const _ExpenseSheet());

/// Mashina olingan narxi (0 yoki bo'sh — o'chiriladi).
Future<int?> showPurchasePriceSheet(BuildContext context, {required int current}) => _sheet(context, _PurchaseSheet(current: current));

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _ExpenseSheet extends StatefulWidget {
  const _ExpenseSheet();

  @override
  State<_ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends State<_ExpenseSheet> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  DateTime _date = today();
  bool _submitted = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  String get _title => _name.text.trim();

  Future<void> _pickDate() async {
    final d = await pickDate(context, title: 'Xarajat sanasi', initial: _date, first: DateTime(2015), last: today());
    if (d != null && mounted) setState(() => _date = d);
  }

  void _save() {
    final amount = parseMoney(_amount.text);
    setState(() => _submitted = true);
    if (_title.isEmpty || amount <= 0) return;
    Navigator.pop<ExpenseInput>(context, (title: _title, amount: amount, date: _date));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final amount = parseMoney(_amount.text);
    return _SheetFrame(
      title: 'Mashinaga xarajat',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in expensePresets)
              ChoiceChip(
                label: Text(o),
                selected: _title == o,
                showCheckmark: false,
                labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _title == o ? c.onAccent : c.ink),
                selectedColor: c.accent,
                backgroundColor: c.card,
                side: BorderSide(color: _title == o ? c.accent : c.line),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                onSelected: (_) => setState(() => _name.text = o),
              ),
          ],
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Xarajat nomi',
          required: true,
          controller: _name,
          capitalize: true,
          maxLength: 120,
          hint: 'Masalan: Old bamper almashtirildi',
          errorText: _submitted && _title.isEmpty ? 'Nima uchun xarajat qilinganini yozing' : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        LabeledField(
          label: 'Summa',
          required: true,
          controller: _amount,
          money: true,
          hint: '0',
          errorText: _submitted && amount <= 0 ? 'Summani kiriting' : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        _DateRow(label: 'Sana', date: _date, onTap: _pickDate),
        const SizedBox(height: 18),
        BigButton(label: 'Qo‘shish', icon: Icons.add_rounded, onPressed: _save),
      ],
    );
  }
}

class _PurchaseSheet extends StatefulWidget {
  const _PurchaseSheet({required this.current});

  final int current;

  @override
  State<_PurchaseSheet> createState() => _PurchaseSheetState();
}

class _PurchaseSheetState extends State<_PurchaseSheet> {
  late final _amount = TextEditingController(text: widget.current > 0 ? formatMoneyPlain(widget.current) : '');

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Olingan narxi',
      children: [
        LabeledField(
          label: 'Mashina necha pulga olindi',
          controller: _amount,
          money: true,
          autofocus: true,
          hint: '0',
          helperText: 'Foyda = sotilgan narx − (olingan narx + xarajatlar)',
        ),
        const SizedBox(height: 18),
        BigButton(label: 'Saqlash', icon: Icons.check_rounded, onPressed: () => Navigator.pop(context, parseMoney(_amount.text))),
      ],
    );
  }
}

/// Yorliq chapda, sana o'ngda — bosilganda sana tanlanadi.
class _DateRow extends StatelessWidget {
  const _DateRow({required this.label, required this.date, required this.onTap});

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.muted),
          ),
        ),
        Material(
          color: c.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: c.line),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.event_outlined, size: 18, color: c.accent),
                  const SizedBox(width: 8),
                  Text(
                    formatDate(date),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

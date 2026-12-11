import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart' show sl;
import '../../../../core/error/app_failure.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/date_sheet.dart';
import '../../../../core/widgets/input_formatters.dart';
import '../../../../core/widgets/kit.dart';
import '../../data/sale_edit_api.dart';
import '../../domain/entities/sale.dart';
import '../../domain/logic/installment.dart';
import '../../domain/logic/sale_edit.dart';
import '../bloc/sales_bloc.dart';

/// Shartnomani tahrirlash (O-2, faqat egasi): forma hozirgi qiymatlar bilan ochiladi,
/// saqlashdan oldin yangi jadval ko'rinadi. Qoidalar `sale_edit.dart` da (veb va backend bilan bir xil).
class SaleEditScreen extends StatefulWidget {
  const SaleEditScreen({super.key, required this.sale});

  final Sale sale;

  static Future<void> open(BuildContext context, Sale sale) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SaleEditScreen(sale: sale)));

  @override
  State<SaleEditScreen> createState() => _SaleEditScreenState();
}

class _SaleEditScreenState extends State<SaleEditScreen> {
  late SaleEditForm _form = SaleEditForm.fromSale(widget.sale);
  late final _name = TextEditingController(text: _form.buyerName);
  late final _phone = TextEditingController(text: formatLocalPhone(_form.phone));
  late final _price = TextEditingController(text: formatMoneyPlain(_form.price));
  late final _down = TextEditingController(text: formatMoneyPlain(_form.down));
  late final _actual = TextEditingController(text: formatMoneyPlain(_form.actualDown ?? _form.down));
  late final _months = TextEditingController(text: '${_form.months}');
  List<TextEditingController> _rowAmounts = [];
  bool _busy = false;
  String? _serverError;

  Sale get sale => widget.sale;

  @override
  void initState() {
    super.initState();
    _syncRowControllers();
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _price, _down, _actual, _months, ..._rowAmounts]) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncRowControllers() {
    for (final c in _rowAmounts) {
      c.dispose();
    }
    _rowAmounts = [for (final r in _form.rows ?? const <ScheduleRow>[]) TextEditingController(text: formatMoneyPlain(r.amount))];
  }

  void _set(SaleEditForm f) => setState(() {
    _form = f;
    _serverError = null;
  });

  void _setRows(List<ScheduleRow>? rows, {bool rebuild = true}) {
    _set(_form.copyWith(rows: () => rows));
    if (rebuild) _syncRowControllers();
  }

  Future<void> _save(Map<String, Object?> patch) async {
    setState(() => _busy = true);
    try {
      await sl<SaleEditApi>().update(sale.id!, patch);
      if (!mounted) return;
      showMessage(ScaffoldMessenger.of(context), 'Shartnoma yangilandi');
      Navigator.of(context).pop();
    } on AppFailure catch (e) {
      if (mounted) setState(() => _serverError = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.watch<SalesBloc>().state;
    final payments = state.paymentsOf(sale.id!);
    final before = state.summaryOf(sale);
    final errors = validateSaleEdit(sale, _form, payments);
    final patch = buildSalePatch(sale, _form);
    final preview = previewSaleEdit(sale, _form, payments);
    final s = preview.summary;
    final rows = _form.rows;
    final canSave = patch.isNotEmpty && errors.isEmpty && !_busy;

    return Scaffold(
      body: Column(
        children: [
          const ScreenHeader(title: 'Shartnomani tahrirlash', close: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text('To‘lovlar saqlanadi. Jadval, qoldiq va holat yangi shartlar bo‘yicha qayta hisoblanadi.', style: TextStyle(color: c.muted, fontSize: 13)),
                const SizedBox(height: 12),
                LabeledField(
                  label: 'Xaridor',
                  required: true,
                  controller: _name,
                  capitalize: true,
                  maxLength: 80,
                  errorText: errors['buyer'],
                  onChanged: (v) => _set(_form.copyWith(buyerName: v)),
                ),
                LabeledField(
                  label: 'Telefon (+998)',
                  controller: _phone,
                  hint: '90 123 45 67',
                  formatters: const [UzLocalPhoneInputFormatter()],
                  errorText: errors['phone'],
                  onChanged: (v) => _set(_form.copyWith(phone: cleanPhoneDigits(v))),
                ),
                LabeledField(
                  label: 'Narxi',
                  required: true,
                  money: true,
                  controller: _price,
                  errorText: errors['price'],
                  onChanged: (v) => _set(_form.copyWith(price: parseMoney(v))),
                ),
                if (sale.isPlan) ...[
                  LabeledField(
                    label: 'Kelishilgan boshlang‘ich to‘lov',
                    money: true,
                    controller: _down,
                    errorText: errors['down'],
                    helperText: 'Bo‘lmasa 0',
                    onChanged: (v) {
                      final down = parseMoney(v);
                      if (_form.actualDown == null) _actual.text = formatMoneyPlain(down);
                      _set(_form.copyWith(down: down));
                    },
                  ),
                  LabeledField(
                    label: 'Amalda olingan',
                    money: true,
                    controller: _actual,
                    errorText: errors['actualDown'],
                    helperText: _form.actualDown == null || _form.actualDown! >= _form.down
                        ? 'To‘liq olingan'
                        : 'Qoldig‘i: ${formatMoney(_form.down - _form.actualDown!)}',
                    onChanged: (v) => _set(_form.copyWith(actualDown: () => actualDownFromInput(parseMoney(v), _form.down))),
                  ),
                  if (rows == null) ...[
                    LabeledField(
                      label: 'Muddat (oy)',
                      required: true,
                      number: true,
                      controller: _months,
                      errorText: errors['months'],
                      onChanged: (v) => _set(_form.copyWith(months: int.tryParse(v) ?? 0)),
                    ),
                    _DateTile(
                      label: 'Birinchi to‘lov kuni',
                      value: _form.firstDue,
                      error: errors['firstDue'],
                      helper: 'To‘lov kuni: har oyning ${paymentDayOf(sale.saleDate, _form.firstDue)}-sanasi',
                      first: DateTime(sale.saleDate.year, sale.saleDate.month, sale.saleDate.day + 1),
                      last: addMonths(sale.saleDate, 3),
                      onPicked: (d) => _set(_form.copyWith(firstDue: d)),
                    ),
                    TextButton.icon(
                      onPressed: s.schedule.isEmpty
                          ? null
                          : () => _setRows([for (final i in s.schedule) (dueDate: i.dueDate, amount: i.amount)]),
                      icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                      label: const Text('Jadvalni qo‘lda o‘zgartirish'),
                    ),
                  ] else
                    ..._rowsEditor(context, rows, errors['rows']),
                ],
                const SizedBox(height: 16),
                const SectionTitle('Saqlangandan keyin'),
                Panel(
                  child: Row(
                    children: [
                      _Compare(label: 'Jami', now: s.total, was: before.total),
                      _Compare(label: 'To‘landi', now: s.paid, was: before.paid),
                      _Compare(label: 'Qoldi', now: s.remaining, was: before.remaining),
                    ],
                  ),
                ),
                if (s.isClosed) ...[const SizedBox(height: 8), const ToneBanner(text: 'Qarz to‘liq yopiladi', tone: Tone.ok)],
                if (errors['total'] != null) ...[const SizedBox(height: 8), ToneBanner(text: errors['total']!, tone: Tone.bad)],
                if (sale.isPlan && s.schedule.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final item in s.schedule) _PreviewRow(item: item),
                ],
                if (_serverError != null) ...[const SizedBox(height: 8), ToneBanner(text: _serverError!, tone: Tone.bad)],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomBar(
        child: BigButton(
          label: 'Saqlash',
          icon: Icons.check_rounded,
          busy: _busy,
          busyLabel: 'Saqlanmoqda',
          onPressed: canSave ? () => _save(patch) : null,
        ),
      ),
    );
  }

  List<Widget> _rowsEditor(BuildContext context, List<ScheduleRow> rows, String? error) {
    final c = context.colors;
    final sum = rows.fold(0, (a, r) => a + r.amount);
    final need = (_form.price - _form.down).clamp(0, 1 << 52);
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            const Expanded(child: Text('Qo‘lda kiritilgan jadval', style: TextStyle(fontWeight: FontWeight.w700))),
            Text('${formatMoney(sum)} / ${formatMoney(need)}', style: TextStyle(color: sum == need ? c.muted : c.bad, fontSize: 13)),
          ],
        ),
      ),
      for (var i = 0; i < rows.length; i++)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _DateTile(
                label: '${i + 1}-oy',
                value: rows[i].dueDate,
                first: DateTime(sale.saleDate.year, sale.saleDate.month, sale.saleDate.day + 1),
                last: addMonths(sale.saleDate, 130),
                onPicked: (d) => _setRows([for (var k = 0; k < rows.length; k++) k == i ? (dueDate: d, amount: rows[k].amount) : rows[k]], rebuild: false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: LabeledField(
                label: 'Summa',
                money: true,
                controller: _rowAmounts[i],
                onChanged: (v) => _setRows([
                  for (var k = 0; k < rows.length; k++) k == i ? (dueDate: rows[k].dueDate, amount: parseMoney(v)) : rows[k],
                ], rebuild: false),
              ),
            ),
            if (rows.length > 1)
              IconButton(
                tooltip: 'Oyni o‘chirish',
                icon: Icon(Icons.delete_outline_rounded, color: c.bad),
                onPressed: () => _setRows([for (var k = 0; k < rows.length; k++) if (k != i) rows[k]]),
              ),
          ],
        ),
      if (error != null) ToneBanner(text: error, tone: Tone.bad),
      Wrap(
        spacing: 8,
        children: [
          if (rows.length < 120)
            TextButton.icon(
              onPressed: () => _setRows([...rows, (dueDate: addMonths(rows.isEmpty ? _form.firstDue : rows.last.dueDate, 1), amount: 0)]),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Oy qo‘shish'),
            ),
          TextButton.icon(
            onPressed: () {
              _months.text = '${rows.length}';
              _set(_form.copyWith(rows: () => null, months: rows.length, firstDue: rows.isEmpty ? null : rows.first.dueDate));
              _syncRowControllers();
            },
            icon: const Icon(Icons.view_agenda_outlined, size: 18),
            label: const Text('Oylarni teng bo‘lish'),
          ),
        ],
      ),
    ];
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({required this.label, required this.value, required this.first, required this.last, required this.onPicked, this.error, this.helper});

  final String label;
  final DateTime value;
  final DateTime first;
  final DateTime last;
  final ValueChanged<DateTime> onPicked;
  final String? error;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final picked = await pickDate(context, initial: value, first: first, last: last, title: label);
          if (picked != null) onPicked(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, errorText: error, helperText: error == null ? helper : null, suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18)),
          child: Text(formatDate(value), style: TextStyle(fontSize: 16, color: c.ink)),
        ),
      ),
    );
  }
}

class _Compare extends StatelessWidget {
  const _Compare({required this.label, required this.now, required this.was});

  final String label;
  final int now;
  final int was;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.muted, fontSize: 13)),
          Text(formatMoney(now), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          if (now != was) Text('avval ${formatMoney(was)}', style: TextStyle(color: c.muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({required this.item});

  final ScheduleItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (label, color) = switch (item.state) {
      InstallmentState.paid => ('To‘langan', c.okInk),
      InstallmentState.partial => ('Qisman: ${formatMoney(item.covered)}', c.warnInk),
      InstallmentState.overdue => ('Kechikkan', c.bad),
      InstallmentState.upcoming => ('Kutilmoqda', c.muted),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 28, child: Text('${item.number}', style: TextStyle(color: c.muted))),
          Expanded(child: Text(formatDate(item.dueDate))),
          Text(formatMoney(item.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(width: 10),
          SizedBox(width: 110, child: Text(label, textAlign: TextAlign.end, style: TextStyle(color: color, fontSize: 13))),
        ],
      ),
    );
  }
}

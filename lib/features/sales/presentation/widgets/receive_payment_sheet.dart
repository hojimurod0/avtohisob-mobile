import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/sale.dart';
import '../../domain/logic/installment.dart';
import '../../../../core/bloc/action_cubit.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../bloc/sales_bloc.dart';
import '../../../../app/home_shell.dart';
import '../../../../core/widgets/kit.dart';
import '../bloc/payment_cubit.dart';
import './payment_receipt_dialog.dart';
import '../../../../core/widgets/date_sheet.dart';

/// Hozir to'lanishi kerak bo'lgan summa va uning nomi.
typedef Due = ({String label, int amount});

/// Kechikkan oylar + shu oy. Shu oy to'lovi hali kelmagan bo'lsa — navbatdagi oy.
Due? dueNow(SaleSummary s, {DateTime? asOf}) {
  if (s.isClosed) return null;
  final now = asOf ?? today();
  final items = s.schedule
      .where(
        (e) =>
            e.state != InstallmentState.paid && (e.dueDate.year < now.year || (e.dueDate.year == now.year && e.dueDate.month <= now.month)),
      )
      .toList();
  if (items.isNotEmpty) {
    final amount = items.fold(0, (sum, e) => sum + e.left);
    final overdue = items.where((e) => e.state == InstallmentState.overdue).length;
    final label = overdue > 0 && items.length > 1
        ? 'Kechikkan va bu oy (${items.length} oy)'
        : overdue > 0
        ? 'Kechikkan to‘lov'
        : 'Bu oy uchun';
    return (label: label, amount: amount);
  }
  final next = s.next;
  if (next != null) return (label: 'Keyingi to‘lov · ${formatDayMonth(next.dueDate)}', amount: next.left);
  return (label: 'Qolgan qarz', amount: s.remaining);
}

/// To'lov qabul qilish: Mijozlar -> Shartnoma -> "To'lov qabul qilish" -> Tekshirish -> Tasdiqlash.
Future<void> showReceivePayment(BuildContext context, Sale sale) {
  final rootContext = context;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => BlocProvider(
      create: (_) => PaymentCubit(saleId: sale.id!, addPayment: sl()),
      child: _ReceiveSheet(sale: sale, hostContext: rootContext),
    ),
  );
}

class ReceivePaymentSheet {
  const ReceivePaymentSheet._();

  static Future<void> show(BuildContext context, {required int saleId}) {
    final sales = context.read<SalesBloc>().state.sales;
    final match = sales.where((s) => s.id == saleId);
    if (match.isEmpty) return Future.value();
    return showReceivePayment(context, match.first);
  }
}

class _ReceiveSheet extends StatefulWidget {
  const _ReceiveSheet({required this.sale, required this.hostContext});

  final Sale sale;
  final BuildContext hostContext;

  @override
  State<_ReceiveSheet> createState() => _ReceiveSheetState();
}

enum _PaymentStep { input, review }

class _ReceiveSheetState extends State<_ReceiveSheet> {
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late DateTime _selectedDate;
  late String _currency;
  late final Due? _due;
  _PaymentStep _step = _PaymentStep.input;

  @override
  void initState() {
    super.initState();
    final summary = context.read<SalesBloc>().state.summaryOf(widget.sale);
    final due = dueNow(summary);
    _due = due;
    final initial = due == null ? 0 : (due.amount < summary.remaining ? due.amount : summary.remaining);
    _amount = TextEditingController(text: initial > 0 ? formatMoneyPlain(initial) : '');
    _note = TextEditingController();
    _selectedDate = today();
    _currency = 'UZS';
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onSuccess(PaymentSuccessData data) {
    // Mijoz sahifasi yopilishidan oldin kerakli obyektlarni olib qo'yamiz.
    final host = widget.hostContext;
    final messenger = ScaffoldMessenger.of(host);
    final car = host.read<InventoryBloc>().state.carById(widget.sale.carId);
    try {} catch (_) {}

    Navigator.pop(context);
    // To'lovdan keyin Mijozlar ochiladi (hisobot mobil ilovada yo'q — saytda).
    HomeShell.open(host, HomeTab.clients);

    // SnackBar o'rniga to'lov cheki (kvitansiya) to'g'ridan-to'g'ri chiroyli ko'rsatiladi
    messenger.hideCurrentSnackBar();
    PaymentReceiptDialog.show(
      host,
      receiptNumber: data.receiptNumber,
      buyerName: widget.sale.buyerName,
      buyerPhone: widget.sale.buyerPhone,
      carModel: car?.model ?? 'Avtomobil',
      carPlate: car?.plate ?? '',
      amount: data.amount,
      currency: data.currency,
      date: data.date,
      method: data.method,
      remainingAfter: data.remainingAfter,
      note: data.note,
      saleId: widget.sale.id,
    );
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(context, title: 'To‘lov sanasi', initial: _selectedDate, first: widget.sale.saleDate, last: today());
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final summary = context.select<SalesBloc, SaleSummary?>((b) => b.state.summaries[widget.sale.id]);
    final state = context.watch<PaymentCubit>().state;
    if (summary == null) return const SizedBox.shrink();

    final amount = parseMoney(_amount.text);
    final tooMuch = amount > summary.remaining;
    final error = tooMuch
        ? 'Qarz qoldig‘idan ko‘p: ko‘pi bilan ${formatMoney(summary.remaining)}'
        : (state.action.status == ActionStatus.failure ? state.action.message : null);

    final allocations = previewPaymentDistribution(sale: widget.sale, summary: summary, paymentAmount: amount);

    final remainingAfter = (summary.remaining - amount).clamp(0, summary.remaining);

    return BlocListener<PaymentCubit, PaymentState>(
      listenWhen: (a, b) => a.action.id != b.action.id && b.action.status == ActionStatus.success,
      listener: (context, s) => _onSuccess(s.action.result! as PaymentSuccessData),
      child: Padding(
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

              if (_step == _PaymentStep.input) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('To‘lov qabul qilish', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                        Text(widget.sale.buyerName, style: TextStyle(fontSize: 14, color: c.muted)),
                      ],
                    ),
                  ],
                ),
                if (_due != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: c.accentBg, borderRadius: BorderRadius.circular(14)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(_due.label, style: TextStyle(fontSize: 13, color: c.accent)),
                        ),
                        Text(
                          formatMoney(_due.amount),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: c.accent,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                LabeledField(
                  label: 'Qabul qilinayotgan summa',
                  controller: _amount,
                  money: true,
                  big: true,
                  autofocus: true,
                  focused: true,
                  helperText: 'Qarz qoldig‘i: ${formatMoney(summary.remaining)}',
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            border: Border.all(color: c.line),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.calendar_today_rounded, size: 18, color: c.icon),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(formatDate(_selectedDate), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'To‘lov usuli',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final (i, m) in PaymentMethod.values.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceButton(
                          label: m.label,
                          icon: switch (m) {
                            PaymentMethod.cash => Icons.payments_rounded,
                            PaymentMethod.card => Icons.credit_card_rounded,
                            PaymentMethod.transfer => Icons.account_balance_rounded,
                          },
                          height: 64,
                          selected: state.method == m,
                          onTap: () => context.read<PaymentCubit>().methodChanged(m),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                LabeledField(
                  label: 'Izoh (ixtiyoriy)',
                  controller: _note,
                  hint: 'Masalan: kim olib keldi',
                  onChanged: (_) => setState(() {}),
                ),

                // Taqsimot rejasi (Distribution Preview)
                if (amount > 0 && allocations.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.pie_chart_outline_rounded, size: 16, color: c.accent),
                            const SizedBox(width: 6),
                            const Text('To‘lov taqsimoti (FIFO)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final alloc in allocations) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    alloc.label,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: alloc.isOverdue ? c.bad : c.ink),
                                  ),
                                ),
                                Text(
                                  formatMoney(alloc.amount),
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: alloc.isOverdue ? c.bad : c.ink),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const Divider(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('To‘lovdan keyingi qarz:', style: TextStyle(fontSize: 12, color: c.muted)),
                            Text(
                              remainingAfter == 0 ? 'To‘liq yopiladi' : formatMoney(remainingAfter),
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: remainingAfter == 0 ? c.okInk : c.ink),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                if (error != null) ...[
                  const SizedBox(height: 12),
                  ToneBanner(text: error, tone: Tone.bad, icon: Icons.error_outline_rounded),
                ],
                const SizedBox(height: 16),
                BigButton(
                  label: amount > 0 ? 'Tekshirish va tasdiqlash' : 'Summani kiriting',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: amount <= 0 || tooMuch ? null : () => setState(() => _step = _PaymentStep.review),
                ),
              ] else ...[
                // REVIEW & CONFIRM STEP
                Row(
                  children: [
                    IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => setState(() => _step = _PaymentStep.input)),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: Text('Ma’lumotlarni tekshiring', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.line),
                  ),
                  child: Column(
                    children: [
                      _reviewRow(c, 'Mijoz', widget.sale.buyerName),
                      _reviewRow(c, 'Sana', formatDate(_selectedDate)),
                      _reviewRow(c, 'To‘lov usuli', state.method.label),
                      if (_note.text.trim().isNotEmpty) _reviewRow(c, 'Izoh', _note.text.trim()),
                      const Divider(height: 20),
                      _reviewRow(c, 'Qabul qilinadigan summa', formatMoney(amount), highlight: true, color: c.accent),
                      const SizedBox(height: 4),
                      _reviewRow(
                        c,
                        'To‘lovdan keyingi qoldiq',
                        remainingAfter == 0 ? 'To‘liq yopiladi' : formatMoney(remainingAfter),
                        highlight: true,
                        color: remainingAfter == 0 ? c.okInk : c.ink,
                      ),
                    ],
                  ),
                ),
                if (allocations.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: c.accentBg, borderRadius: BorderRadius.circular(14)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Yopiladigan qarzlar (${allocations.length} ta):',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.accent),
                        ),
                        const SizedBox(height: 6),
                        for (final alloc in allocations) ...[
                          Text('• ${alloc.label}: ${formatMoney(alloc.amount)}', style: TextStyle(fontSize: 12, color: c.accent)),
                        ],
                      ],
                    ),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 12),
                  ToneBanner(text: error, tone: Tone.bad, icon: Icons.error_outline_rounded),
                ],
                const SizedBox(height: 20),
                BigButton(
                  label: 'Tasdiqlash va qabul qilish',
                  icon: Icons.check_rounded,
                  busy: state.action.isBusy,
                  busyLabel: 'To‘lov qabul qilinmoqda',
                  onPressed: () => context.read<PaymentCubit>().submit(
                    amount: amount,
                    currency: _currency,
                    date: _selectedDate,
                    note: _note.text.trim(),
                    remainingBefore: summary.remaining,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _reviewRow(AppColors c, String label, String value, {bool highlight = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: c.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: highlight ? 15 : 13,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                color: color ?? c.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

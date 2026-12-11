import '../../../../core/widgets/shimmer.dart';
import '../../../../app/app_refresh.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/utils/launchers.dart';
import '../../../cars/domain/entities/car.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/sale.dart';
import '../../domain/logic/installment.dart';
import '../../domain/logic/sale_cancel.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import '../../../../core/widgets/input_formatters.dart';
import '../../domain/logic/sms_templates.dart';
import '../../../../core/bloc/action_cubit.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../bloc/sales_bloc.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../domain/logic/passport_validation.dart';
import '../widgets/passport_id_fields.dart';
import '../widgets/passport_photo.dart';
import '../../../cars/presentation/widgets/seller_passport_card.dart';
import '../widgets/receive_payment_sheet.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../bloc/contract_cubit.dart';
import '../../../../core/constants/app_info.dart';
import '../../../auth/presentation/user_access.dart';
import '../widgets/public_link_card.dart';
import 'sale_edit_screen.dart';
import '../widgets/share_message_sheet.dart';
import '../../../../core/widgets/motion.dart';

part 'contract_money.dart';
part 'contract_extras.dart';
part 'contract_client_card.dart';

/// Mijoz sahifasi — qisqa va tushunarli: kim, qaysi mashina, qancha to'ladi, qancha qoldi,
/// oyma-oy to'lovlar. Pastda doim "To'lovni qabul qilish" tugmasi.
class ContractScreen extends StatelessWidget {
  const ContractScreen({super.key, required this.saleId, this.allowPayment = true});

  final int saleId;
  final bool allowPayment;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ContractCubit(
        saleId: saleId,
        deletePayment: context.read(),
        cancelSale: context.read(),
        voidPayment: context.read(),
        attachPassport: context.read(),
        updatePassportIds: context.read(),
        passportImages: context.read(),
      ),
      child: ActionFeedback<ContractCubit, ActionState>(
        select: (s) => s,
        onSuccess: (context, action) {
          // M-1: bekor qilingandan keyin sahifa qoladi — "Bekor qilingan · qaytarildi … · ushlab qolindi …" ko'rinadi.
        },
        child: _ContractView(saleId: saleId, allowPayment: allowPayment),
      ),
    );
  }
}

class _ContractView extends StatelessWidget {
  const _ContractView({required this.saleId, required this.allowPayment});

  final int saleId;
  final bool allowPayment;

  /// M-1: bekor qilish — "Mijozga qaytarilgan summa" (standart — hammasi, 0 … to'langan) va sabab.
  /// Avvalgi sotuv — tuzatish (O-1): summa so'ralmaydi.
  Future<void> _cancel(BuildContext context, String carName, {required int paid, required bool legacy}) async {
    final cubit = context.read<ContractCubit>();
    final res = await showDialog<({int? refund, String reason})>(
      context: context,
      builder: (_) => _CancelSaleDialog(carName: carName, paid: paid, legacy: legacy),
    );
    if (res == null) return;
    await cubit.cancelSale(refund: legacy ? null : res.refund, paid: paid, reason: res.reason);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sales = context.watch<SalesBloc>().state;
    final sale = sales.saleById(saleId);
    final car = context.select<InventoryBloc, Car?>((b) => b.state.carById(sale?.carId ?? -1));
    if (sale == null) {
      return const Scaffold(
        body: SafeArea(
          child: EmptyHint(icon: Icons.search_off, title: 'Mijoz topilmadi'),
        ),
      );
    }
    final s = sales.summaryOf(sale);
    final payments = [...sales.paymentsOf(sale.id!)]..sort((a, b) => b.date.compareTo(a.date));
    final due = dueNow(s, asOf: sales.asOf);
    final now = sales.asOf ?? today();
    final owner = context.isOwner;
    final cancelled = sale.isCancelled;

    return Scaffold(
      body: AppRefresh(
        child: Column(
          children: [
            ScreenHeader(
              title: sale.buyerName,
              actions: [
                IconButton(
                  tooltip: 'Shartnomani ulashish',
                  icon: Icon(Icons.share_outlined, color: c.ink, size: 22),
                  onPressed: () {
                    final text = SmsTemplates.fullContractText(
                      sale: sale,
                      summary: s,
                      carModel: car?.model ?? 'Avtomobil',
                      carPlate: car?.plate ?? '',
                      carYear: car?.year,
                    );
                    shareText(context, text, subject: 'Shartnoma: ${sale.buyerName} - ${car?.model ?? "Avtomobil"}');
                  },
                ),
                PopupMenuButton<String>(
                  tooltip: 'Amallar',
                  icon: Icon(Icons.more_vert_rounded, color: c.ink, size: 22),
                  onSelected: (val) {
                    if (val == 'cancel') {
                      _cancel(context, car?.model ?? 'Mashina', paid: s.paid, legacy: sale.isLegacy);
                    } else if (val == 'edit') {
                      SaleEditScreen.open(context, sale);
                    } else if (val == 'remind') {
                      _sendReminder(context, sale, s, car?.model ?? 'Avtomobil');
                    }
                  },
                  itemBuilder: (_) => [
                    if (!cancelled && sale.isPlan && !s.isClosed)
                      const PopupMenuItem(
                        value: 'remind',
                        child: Row(children: [Icon(Icons.sms_outlined, size: 18), SizedBox(width: 8), Text('Eslatma yuborish')]),
                      ),
                    // Shartnomani tuzatish (O-2) — faqat egasiga.
                    if (owner && !cancelled)
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(children: [Icon(Icons.edit_outlined, size: 18), SizedBox(width: 8), Text('Tahrirlash')]),
                      ),
                    // Sotuvni bekor qilish — faqat egasiga.
                    if (owner && !cancelled)
                    PopupMenuItem(
                      value: 'cancel',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded, size: 18, color: context.colors.bad),
                          const SizedBox(width: 8),
                          Text('Sotuvni bekor qilish', style: TextStyle(color: context.colors.bad)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Expanded(
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                children: [
                  ContentWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ClientCard(sale: sale, summary: s, car: car),
                        // Kim sotgani (sotuvni kiritgan) — v3: hammaga.
                        if (sale.createdByName.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                            child: Text('Sotgan: ${sale.createdByName}', style: TextStyle(fontSize: 13, color: c.muted)),
                          ),
                        const SizedBox(height: 12),
                        // Pul, jadval va to'lovlar — yangilanayotganda shimmer (mijoz ma'lumotlari joyida qoladi).
                        RefreshSkeleton(
                          skeleton: const _ContractSkeleton(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (cancelled)
                                _CancelledCard(cancel: sale.cancel!, paid: s.paid)
                              else
                                _MoneyCard(sale: sale, summary: s),
                              if (!cancelled && sale.isPlan && s.schedule.isNotEmpty) ...[
                                const SizedBox(height: 18),
                                _ScheduleSection(schedule: s.schedule, now: now),
                              ],
                              if (payments.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                _History(payments: payments, owner: owner && !cancelled),
                              ],
                            ],
                          ),
                        ),
                        // Mijozga ochiq qarz havolasi — faqat nasiya.
                        if (sale.isPlan && !cancelled) ...[
                          const SizedBox(height: 12),
                          PublicLinkCard(sale: sale, dealership: _dealership(context)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: !allowPayment || cancelled
          ? null
          : BottomBar(
              child: due == null
                  ? const BigButton(label: 'Qarz to‘liq yopilgan', icon: Icons.verified_rounded, onPressed: null)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(due.label, style: TextStyle(fontSize: 14, color: c.muted)),
                              ),
                              Text(formatSom(due.amount), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                        BigButton(
                          label: 'To‘lovni qabul qilish',
                          icon: Icons.check_rounded,
                          onPressed: () => showReceivePayment(context, sale),
                        ),
                      ],
                    ),
            ),
    );
  }
}


class _CancelSaleDialog extends StatefulWidget {
  const _CancelSaleDialog({required this.carName, required this.paid, required this.legacy});

  final String carName;
  final int paid;
  final bool legacy;

  @override
  State<_CancelSaleDialog> createState() => _CancelSaleDialogState();
}

class _CancelSaleDialogState extends State<_CancelSaleDialog> {
  late final _refund = TextEditingController(text: formatMoneyPlain(widget.paid));
  final _reason = TextEditingController(text: 'Mijoz qaytardi');

  @override
  void dispose() {
    _refund.dispose();
    _reason.dispose();
    super.dispose();
  }

  int? get _refundValue {
    final digits = _refund.text.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? 0 : int.tryParse(digits);
  }

  @override
  Widget build(BuildContext context) {
    final refund = _refundValue;
    final err = widget.legacy ? null : refundError(widget.paid, refund);
    final reasonOk = _reason.text.trim().length >= 3;
    return AlertDialog(
      title: const Text('Sotuvni bekor qilish'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.legacy
                  ? 'Avvalgi (tarixdan kiritilgan) sotuv bekor qilinadi: to‘lovlari kassadan chiqadi, ${widget.carName} ombordan ham olib tashlanadi.'
                  : '${widget.carName} omborga qaytadi. To‘lovlar tarixda qoladi; qaytarilgan summa bugun kassadan chiqim bo‘ladi.',
            ),
            if (!widget.legacy) ...[
              const SizedBox(height: 12),
              TextField(
                key: const Key('cancel-refund'),
                controller: _refund,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, MoneyInputFormatter()],
                decoration: InputDecoration(
                  labelText: 'Mijozga qaytarilgan summa',
                  prefixText: '\$ ',
                  errorText: err,
                  helperText: 'To‘langan: ${formatMoney(widget.paid)} · ushlab qolinadi: ${formatMoney(keptOf(widget.paid, refund ?? 0))}',
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const Key('cancel-reason'),
              controller: _reason,
              decoration: InputDecoration(labelText: 'Sababi', errorText: reasonOk ? null : 'Kamida 3 ta belgi'),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Yo‘q')),
        TextButton(
          key: const Key('cancel-confirm'),
          onPressed: err != null || !reasonOk
              ? null
              : () => Navigator.pop(context, (refund: widget.legacy ? null : refund, reason: _reason.text.trim())),
          child: const Text('Bekor qilish', style: TextStyle(color: Colors.red)),
        ),
      ],
    );
  }
}

/// M-1: bekor qilingan sotuv — to'langan, mijozga qaytarilgan va ushlab qolingan pul; qarz va kechikish yo'q.
class _CancelledCard extends StatelessWidget {
  const _CancelledCard({required this.cancel, required this.paid});

  final SaleCancel cancel;
  final int paid;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final known = cancel.refundAmount != null;
    final meta = [
      if (cancel.refundDate != null) formatDate(cancel.refundDate!),
      if (cancel.by.isNotEmpty) 'bekor qildi: ${cancel.by}',
      if (cancel.reason.isNotEmpty) 'sababi: ${cancel.reason}',
    ].join(' · ');
    return Panel(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            cancelLine(cancel.refundAmount, cancel.keptAmount),
            key: const Key('cancel-line'),
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.bad),
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(meta, style: TextStyle(fontSize: 13, color: c.muted)),
          ],
          if (known) ...[
            const SizedBox(height: 10),
            _DetailRow(label: 'To‘langan', value: formatMoney(paid)),
            const SizedBox(height: 4),
            _DetailRow(label: 'Mijozga qaytarildi', value: formatMoney(cancel.refundAmount!)),
            const SizedBox(height: 4),
            _DetailRow(label: 'Ushlab qolindi', value: formatMoney(cancel.keptAmount), highlight: true),
          ],
          const SizedBox(height: 8),
          Text(
            known
                ? 'Qarz va kechikish yo‘q. To‘lovlar tarixda qoladi; qaytarilgan summa bekor qilingan kuni kassadan chiqim.'
                : 'Qarz va kechikish yo‘q.',
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
        ],
      ),
    );
  }
}

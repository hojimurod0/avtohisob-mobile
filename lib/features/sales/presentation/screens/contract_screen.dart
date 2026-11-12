import '../../../../core/widgets/shimmer.dart';
import '../../../../app/app_refresh.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/sms_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/utils/launchers.dart';
import '../../../cars/domain/entities/car.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/sale.dart';
import '../../domain/logic/installment.dart';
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
import '../../../../core/widgets/motion.dart';

part 'contract_money.dart';
part 'contract_extras.dart';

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
          if (action.result == ContractCubit.cancelled) Navigator.pop(context);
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

  Future<void> _cancel(BuildContext context, String carName) async {
    final cubit = context.read<ContractCubit>();
    final ok = await confirmAction(
      context,
      title: 'Sotuvni bekor qilish',
      message: 'Shartnoma va barcha to‘lovlar o‘chadi, $carName omborga qaytadi. Bu amalni qaytarib bo‘lmaydi.',
      confirmLabel: 'Bekor qilish',
      destructive: true,
    );
    if (ok) await cubit.cancelSale();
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
                      _cancel(context, car?.model ?? 'Mashina');
                    } else if (val == 'sms' && sale.buyerPhone.isNotEmpty) {
                      final msg = SmsTemplates.reminderFor(
                        sale: sale,
                        summary: s,
                        carModel: car?.model ?? 'Avtomobil',
                        signature: _signature(context),
                      );
                      context.read<SmsService>().send(context: context, phone: sale.buyerPhone, message: msg);
                    }
                  },
                  itemBuilder: (_) => [
                    if (sale.buyerPhone.isNotEmpty)
                      const PopupMenuItem(
                        value: 'sms',
                        child: Row(children: [Icon(Icons.sms_outlined, size: 18), SizedBox(width: 8), Text('SMS eslatma yuborish')]),
                      ),
                    const PopupMenuItem(
                      value: 'cancel',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Sotuvni bekor qilish', style: TextStyle(color: Colors.red)),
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
                        const SizedBox(height: 12),
                        // Pul, jadval va to'lovlar — yangilanayotganda shimmer (mijoz ma'lumotlari joyida qoladi).
                        RefreshSkeleton(
                          skeleton: const _ContractSkeleton(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _MoneyCard(sale: sale, summary: s),
                              if (sale.isPlan && s.schedule.isNotEmpty) ...[
                                const SizedBox(height: 18),
                                _ScheduleSection(schedule: s.schedule, now: now),
                              ],
                              if (payments.isNotEmpty) ...[const SizedBox(height: 12), _History(payments: payments)],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: !allowPayment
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

/// Mijoz: batafsil ma'lumotlar — ism, telefon, holat, mashina ma'lumotlari, shartnoma shartlari.
class _ClientCard extends StatelessWidget {
  const _ClientCard({required this.sale, required this.summary, required this.car});

  final Sale sale;
  final SaleSummary summary;
  final Car? car;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final carModel = car?.model ?? 'Mashina';
    final plate = car?.plate ?? '';
    final carDetails = car?.details ?? '';

    final (String statusText, Color statusBg, Color statusInk) = summary.isClosed
        ? ('To‘liq yopilgan', c.okBg, c.okInk)
        : summary.isOverdue
        ? ('Kechikkan', c.badBg, c.bad)
        : ('To‘lab bormoqda', c.track, c.ink);

    return Panel(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Mijoz ismi, telefon va qo'ng'iroq/sms tugmalari
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: c.okBg, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(
                  sale.buyerName.trim().isEmpty ? '?' : sale.buyerName.trim()[0].toUpperCase(),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.accent),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sale.buyerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sale.buyerPhone.isEmpty ? 'Telefon kiritilmagan' : formatPhoneNumber(sale.buyerPhone),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Holat va shartnoma sanasi
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  statusText,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: statusInk),
                ),
              ),
            ],
          ),
          if (sale.buyerPhone.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => callPhone(context, sale.buyerPhone),
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accent,
                      foregroundColor: c.onAccent,
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.phone_rounded, size: 18),
                    label: const Text('Qo‘ng‘iroq', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final msg = SmsTemplates.reminderFor(
                        sale: sale,
                        summary: summary,
                        carModel: carModel,
                        signature: _signature(context),
                      );
                      context.read<SmsService>().send(context: context, phone: sale.buyerPhone, message: msg);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.accent,
                      side: BorderSide(color: c.accent, width: 1.5),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.sms_rounded, size: 18),
                    label: const Text('SMS eslatma', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Divider(height: 1, color: c.divider),
          const SizedBox(height: 12),

          // Yangi egasi (xaridor) pasporti: raqam va JShShIR (bosilsa tahrirlanadi); telefonda — oldi va orqasi rasmi
          // (bosilsa kattalashadi), yo'q tomonni shu yerda olish, borini almashtirish mumkin.
          Text(
            'Pasport — yangi egasi',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted),
          ),
          const SizedBox(height: 8),
          _PassportIds(sale: sale),
          if (!kIsWeb) ...[
            const SizedBox(height: 8),
            const PassportUploadProgress<ContractCubit>(),
            PassportSidesRow(
              front: sale.passportPhoto,
              back: sale.passportPhotoBack,
              onCapture: (back) async {
                final cubit = context.read<ContractCubit>();
                if (cubit.state.isBusy) return;
                final source = await askPhotoSource(context);
                if (source != null) await cubit.attachPassport(source, back: back);
              },
            ),
          ],
          // Eski egasi — mashina kimdan olingan (mashina kartasidagi ma'lumot).
          if (car case final owner? when owner.sellerName.isNotEmpty || owner.sellerPhone.isNotEmpty || owner.hasSellerPassport) ...[
            const SizedBox(height: 12),
            Text(
              'Eski egasi — kimdan olingan',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted),
            ),
            const SizedBox(height: 8),
            SellerPassportCard(car: owner),
          ],

          const SizedBox(height: 12),

          // 2. Mashina ma'lumotlari
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Icon(Icons.directions_car_rounded, size: 22, color: c.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plate.isEmpty ? carModel : '$carModel · $plate',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      if (carDetails.isNotEmpty)
                        Text(
                          carDetails,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. Shartnoma shartlari
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.line),
            ),
            child: Column(
              children: [
                _DetailRow(label: 'Shartnoma turi', value: sale.isPlan ? 'Nasiya (${sale.months} oy)' : 'Naqd sotuv'),
                const SizedBox(height: 8),
                _DetailRow(label: 'Sotilgan sana', value: formatDate(sale.saleDate)),
                if (sale.isPlan) ...[
                  const SizedBox(height: 8),
                  _DetailRow(label: 'Boshlang‘ich to‘lov', value: formatSom(sale.downPayment)),
                  const SizedBox(height: 8),
                  _DetailRow(
                    label: 'Oylik to‘lov',
                    value: sale.hasCustomSchedule ? 'Qo‘lda kiritilgan reja (jadvalda)' : '${formatSom(sale.monthlyPayment)} / oy',
                    highlight: true,
                  ),
                  const SizedBox(height: 8),
                  _DetailRow(label: 'Birinchi to‘lov kuni', value: formatDate(sale.firstDue)),
                  if (sale.ratePercent > 0) ...[
                    const SizedBox(height: 8),
                    _DetailRow(label: 'Ustama foiz', value: formatPercent(sale.ratePercent)),
                  ],
                ],
              ],
            ),
          ),

          // 5. Izoh agar bo'lsa
          if (sale.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: c.track.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(10)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.notes_rounded, size: 16, color: c.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(sale.note, style: TextStyle(fontSize: 12, color: c.muted)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

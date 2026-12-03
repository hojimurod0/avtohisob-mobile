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
    final owner = context.isOwner;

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
                    } else if (val == 'remind') {
                      _sendReminder(context, sale, s, car?.model ?? 'Avtomobil');
                    }
                  },
                  itemBuilder: (_) => [
                    if (sale.isPlan && !s.isClosed)
                      const PopupMenuItem(
                        value: 'remind',
                        child: Row(children: [Icon(Icons.sms_outlined, size: 18), SizedBox(width: 8), Text('Eslatma yuborish')]),
                      ),
                    // Sotuvni bekor qilish — faqat egasiga.
                    if (owner)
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
                              _MoneyCard(sale: sale, summary: s),
                              if (sale.isPlan && s.schedule.isNotEmpty) ...[
                                const SizedBox(height: 18),
                                _ScheduleSection(schedule: s.schedule, now: now),
                              ],
                              if (payments.isNotEmpty) ...[const SizedBox(height: 12), _History(payments: payments, owner: owner)],
                            ],
                          ),
                        ),
                        // Mijozga ochiq qarz havolasi — faqat nasiya.
                        if (sale.isPlan) ...[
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

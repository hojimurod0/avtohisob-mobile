import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../cars/domain/entities/car.dart';
import '../../../../app/home_shell.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../bloc/sales_bloc.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../../core/constants/app_info.dart';
import '../../../../core/utils/launchers.dart';
import '../../../../core/services/sms_service.dart';
import '../../domain/entities/sale.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/logic/installment.dart';
import '../../domain/logic/sms_templates.dart';
import '../../../../core/widgets/motion.dart';

/// Sotuvdan keyin: qisqa, tartibli ma'lumot va tayyor tugmasi.
/// Xaridor telefoni kiritilgan bo'lsa — "SMS yuborilsinmi?" oynasi chiqadi.
class SoldScreen extends StatefulWidget {
  const SoldScreen({super.key, required this.saleId});

  final int saleId;

  @override
  State<SoldScreen> createState() => _SoldScreenState();
}

class _SoldScreenState extends State<SoldScreen> {
  bool _offered = false;

  int get saleId => widget.saleId;

  /// Xaridorga sotuv ma'lumoti: qancha berdi, qancha qoldi, necha oy, har oy qancha.
  String _message(Sale sale, SaleSummary summary, Car? car) => SmsTemplates.saleConfirmation(
    buyerName: sale.buyerName,
    carModel: car?.model ?? 'Avtomobil',
    carPlate: car?.plate ?? '',
    isPlan: sale.isPlan,
    price: sale.contractTotal,
    paid: summary.paid,
    remaining: summary.remaining,
    saleDate: sale.saleDate,
    months: sale.months,
    monthly: sale.monthlyPayment,
    lastMonthly: sale.lastPayment,
    firstDue: sale.isPlan ? sale.firstDue : null,
    lastDue: sale.isPlan && summary.schedule.isNotEmpty ? summary.schedule.last.dueDate : null,
    signature: _signature(),
  );

  /// SMS imzosi: avtosalon nomi (bo'lmasa — AvtoHisob).
  String _signature() {
    final name = context.read<AuthBloc>().state.user?.dealershipName.trim() ?? '';
    return name.isEmpty ? 'AvtoHisob' : name;
  }

  /// Sotuv ma'lumoti yuklangach bir marta taklif qilinadi.
  void _maybeOffer(Sale sale, SaleSummary summary, Car? car) {
    if (_offered || sale.buyerPhone.isEmpty) return;
    _offered = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _offerSms(sale, summary, car);
    });
  }

  Future<void> _offerSms(Sale sale, SaleSummary summary, Car? car) async {
    final message = _message(sale, summary, car);
    final send = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _SmsOfferSheet(sale: sale, summary: summary, message: message),
    );
    if (send != true || !mounted) return;
    await context.read<SmsService>().send(context: context, phone: sale.buyerPhone, message: message);
    // SMS ilovasidan qaytganda — Kassa ochiq turadi.
    if (mounted) HomeShell.open(context, HomeTab.cars);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sales = context.watch<SalesBloc>().state;
    final sale = sales.saleById(saleId);
    if (sale == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final car = context.select<InventoryBloc, Car?>((b) => b.state.carById(sale.carId));
    final summary = sales.summaryOf(sale);
    _maybeOffer(sale, summary, car);
    final cur = currencyLabel(sale.currency);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          children: [
            ContentWidth(
              maxWidth: ContentWidth.form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Muvaffaqiyatli sotuv nishoni
                  Center(
                    child: SuccessBadge(size: 64, color: c.accent, iconColor: c.onAccent, shadow: true),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Mashina sotildi ✓',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatDate(sale.saleDate),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: c.muted, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 20),

                  // 1. Mashina kartasi (ixcham va tartibli)
                  Panel(
                    radius: 16,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(color: c.accentBg, borderRadius: BorderRadius.circular(12)),
                              child: Icon(Icons.directions_car_rounded, color: c.accent, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    car?.model ?? 'Mashina',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [if (car?.year != null) '${car!.year}-yil', if ((car?.plate ?? '').isNotEmpty) car!.plate].join(' · '),
                                    style: TextStyle(fontSize: 13, color: c.muted),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(color: sale.isPlan ? c.warnBg : c.accentBg, borderRadius: BorderRadius.circular(8)),
                              child: Text(
                                sale.isPlan ? 'Nasiya' : 'Naqd',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: sale.isPlan ? c.warnInk : c.accent),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),

                        // Xaridor ma'lumoti
                        Row(
                          children: [
                            Icon(Icons.person_outline_rounded, size: 18, color: c.muted),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(sale.buyerName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            ),
                            if (sale.buyerPhone.isNotEmpty)
                              Text(
                                sale.buyerPhone,
                                style: TextStyle(fontSize: 13, color: c.muted, fontWeight: FontWeight.w500),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2. To'lov tafsilotlari (qisqa va tartibli)
                  Panel(
                    radius: 16,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _summaryRow(c, 'Kelishilgan narx', '${formatMoney(sale.price)} $cur', isMain: true),
                        if (sale.isPlan) ...[
                          const SizedBox(height: 8),
                          _summaryRow(c, 'Boshlang‘ich to‘lov', '${formatMoney(sale.initialDownPaymentPaid)} $cur'),
                          const SizedBox(height: 8),
                          _summaryRow(c, 'Oylik to‘lov', '${formatMoney(sale.monthlyPayment)} $cur (${sale.months} oy)'),
                          const SizedBox(height: 8),
                          _summaryRow(c, 'Qolgan qarz', '${formatMoney(summary.remaining)} $cur', isWarn: true),
                        ] else ...[
                          const SizedBox(height: 8),
                          _summaryRow(c, 'To‘lov holati', 'To‘liq to‘langan ✓', isOk: true),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Hisobot mobil ilovada yo'q — saytda shu sotuvning shartnomasi ochiladi.
                  Panel(
                    radius: 16,
                    padding: const EdgeInsets.all(16),
                    onTap: () => openWebsite(context, AppInfo.saleUrl(saleId)),
                    child: Row(
                      children: [
                        Icon(Icons.bar_chart_rounded, color: c.accent, size: 26),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Shartnoma va hisobotni saytda ko‘ring',
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                Uri.parse(AppInfo.webUrl).host,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: c.accent,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.open_in_new_rounded, color: c.icon, size: 20),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomBar(
        border: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (sale.buyerPhone.isNotEmpty) ...[
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () => _offerSms(sale, summary, car),
                  icon: const Icon(Icons.sms_outlined),
                  label: const Text('Xaridorga SMS yuborish', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 4),
            ],
            Row(
              children: [
                Expanded(
                  child: BigButton(label: 'Saytda ko‘rish', outline: true, onPressed: () => openWebsite(context, AppInfo.saleUrl(saleId))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BigButton(label: 'Tayyor', onPressed: () => HomeShell.open(context, HomeTab.cars)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(AppColors c, String label, String value, {bool isMain = false, bool isOk = false, bool isWarn = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: isMain ? 14 : 13, fontWeight: isMain ? FontWeight.w600 : FontWeight.w500, color: c.muted),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isMain ? 16 : 13,
            fontWeight: isMain || isOk || isWarn ? FontWeight.w700 : FontWeight.w600,
            color: isOk ? c.okInk : (isWarn ? c.warnInk : (isMain ? c.ink : c.ink)),
          ),
        ),
      ],
    );
  }
}

/// "SMS yuborilsinmi?" — xaridorga ketadigan ma'lumot va matn ko'rinib turadi.
class _SmsOfferSheet extends StatelessWidget {
  const _SmsOfferSheet({required this.sale, required this.summary, required this.message});

  final Sale sale;
  final SaleSummary summary;
  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cur = currencyLabel(sale.currency);
    final rows = <(String, String, Color?)>[
      ('Narxi', '${formatMoney(sale.contractTotal)} $cur', null),
      ('To‘ladi', '${formatMoney(summary.paid)} $cur', c.okInk),
      if (sale.isPlan) ...[
        ('Qoldi', '${formatMoney(summary.remaining)} $cur', c.warnInk),
        ('Muddat', '${sale.months} oy', null),
        ('Har oy', '${formatMoney(sale.monthlyPayment)} $cur', null),
        ('1-to‘lov', formatDate(sale.firstDue), null),
      ],
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.sms_outlined, color: c.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Xaridorga SMS yuborilsinmi?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    Text('${sale.buyerName} · ${sale.buyerPhone}', style: TextStyle(fontSize: 13, color: c.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Panel(
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(r.$1, style: TextStyle(fontSize: 14, color: c.muted)),
                        ),
                        Text(
                          r.$2,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: r.$3 ?? c.ink),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'SMS matni',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.muted),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(12)),
            child: Text(message, style: const TextStyle(fontSize: 13, height: 1.4)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: BigButton(label: 'Keyinroq', outline: true, onPressed: () => Navigator.pop(context, false)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BigButton(label: 'SMS yuborish', icon: Icons.send_rounded, onPressed: () => Navigator.pop(context, true)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

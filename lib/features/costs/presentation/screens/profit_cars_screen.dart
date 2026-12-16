import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../../cars/presentation/screens/car_detail_screen.dart';
import '../../../cars/presentation/screens/cars_screen.dart' show PlateBadge;
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../domain/entities/car_expense.dart';
import '../../../reports/domain/entities/profit_report.dart';
import '../../domain/logic/costs.dart';
import '../../domain/logic/profit_ranges.dart';
import '../bloc/profit_cubit.dart';

/// Davrda sotilgan mashinalar: har biri qanchaga olingan, qancha xarajat qilingan, qanchaga sotilgan va foyda / zarar.
/// Mashinani bossangiz — mashina sahifasi (olingan narxi va xarajatlar o'sha yerda kiritiladi).
/// Ro'yxat — ilovadagi ma'lumotdan (har mashina alohida); "Jami" — serverdagi davr hisobotidan (BL-01, vebdagi kabi).
/// Ilovadagi nusxa orqada qolsa (boshqa qurilmada o'zgargan) ular farq qilishi mumkin — shunda izoh chiqadi.
class ProfitCarsScreen extends StatelessWidget {
  const ProfitCarsScreen({super.key, required this.period});

  final ProfitPeriod period;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final expenses = context.select<ProfitCubit, Map<int, List<CarExpense>>>((cubit) => cubit.state.expenses);
    final report = context.select<ProfitCubit, ProfitReport?>((cubit) => cubit.state.reports[profitMainRange(period)]?.report);
    final cars = context.watch<InventoryBloc>().state.cars;
    final sales = context.watch<SalesBloc>().state.sales;
    final rows = soldInPeriod(
      sales: sales,
      cars: {
        for (final car in cars)
          if (car.id != null) car.id!: car,
      },
      expenses: expenses,
      period: period,
    );
    final total = report == null ? null : periodFigures(report, period);
    final counted = rows.where((r) => r.cost.known);
    int sum(int Function(SaleProfit r) f) => counted.fold(0, (a, r) => a + f(r));
    final rowsDiffer =
        total != null &&
        (sum((r) => r.cost.purchase) != total.purchase ||
            sum((r) => r.cost.extra) != total.carExpenses ||
            sum((r) => r.revenue) != total.knownRevenue);

    return Scaffold(
      body: Column(
        children: [
          ScreenHeader(title: 'Sotilgan mashinalar', subtitle: '${period.label} · ${rows.length} ta'),
          Expanded(
            child: rows.isEmpty
                ? const EmptyHint(
                    icon: Icons.directions_car_outlined,
                    title: 'Bu davrda sotuv yo‘q',
                    message: 'Boshqa oy yoki yilni tanlang',
                  )
                : ListView(
                    padding: pagePadding(context, top: 8, bottom: 28, maxWidth: 720),
                    children: [
                      for (final r in rows) ...[
                        _CarProfitCard(
                          row: r,
                          onTap: () =>
                              Navigator.push(context, MaterialPageRoute<void>(builder: (_) => CarDetailScreen(carId: r.sale.carId))),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (total != null && total.knownCount > 0) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Jami',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c.ink),
                        ),
                        const SizedBox(height: 8),
                        Panel(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                          child: _Numbers(
                            purchase: total.purchase,
                            expenses: total.carExpenses,
                            revenue: total.knownRevenue,
                            profit: total.grossProfit,
                          ),
                        ),
                        if (rowsDiffer) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Ro‘yxat ilovadagi ma’lumotdan; jami serverdan — farq bo‘lsa «Foyda» sahifasini pastga tortib yangilang.',
                            style: TextStyle(fontSize: 12.5, color: c.muted),
                          ),
                        ],
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _CarProfitCard extends StatelessWidget {
  const _CarProfitCard({required this.row, required this.onTap});

  final SaleProfit row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = row;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.car?.model ?? 'Mashina',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.muted),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              if ((r.car?.plate ?? '').isNotEmpty) ...[PlateBadge(plate: r.car!.plate), const SizedBox(width: 8)],
              Text('Sotildi: ${formatDate(r.sale.saleDate)}', style: TextStyle(fontSize: 12.5, color: c.muted)),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: r.cost.known
                ? _Numbers(purchase: r.cost.purchase, expenses: r.cost.extra, revenue: r.revenue, profit: r.profit!)
                : Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Line(label: 'Sotilgan narxi', value: formatMoney(r.revenue)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              r.cost.loaded ? Icons.edit_note_rounded : Icons.hourglass_empty_rounded,
                              size: 18,
                              color: r.cost.loaded ? c.warnInk : c.muted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                r.cost.loaded ? 'Olingan narxi kiritilmagan — bosib kiriting' : 'Yuklanmoqda…',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: r.cost.loaded ? c.warnInk : c.muted),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Olingan narxi, Xarajat, Sotilgan narxi va Foyda / Zarar — ustma-ust qatorlar.
class _Numbers extends StatelessWidget {
  const _Numbers({required this.purchase, required this.expenses, required this.revenue, required this.profit});

  final int purchase;
  final int expenses;
  final int revenue;
  final int profit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loss = profit < 0;
    return Column(
      children: [
        _Line(label: 'Olingan narxi', value: formatMoney(purchase)),
        _Line(label: 'Xarajat', value: expenses > 0 ? formatMoney(expenses) : '—'),
        _Line(label: 'Sotilgan narxi', value: formatMoney(revenue)),
        _Line(label: loss ? 'Zarar' : 'Foyda', value: formatMoney(profit), color: loss ? c.bad : c.okInk, strong: true, last: true),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, this.color, this.strong = false, this.last = false});

  final String label;
  final String value;
  final Color? color;
  final bool strong;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 14, fontWeight: strong ? FontWeight.w800 : FontWeight.w500, color: color ?? c.muted),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: strong ? 17 : 15,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              color: color ?? c.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

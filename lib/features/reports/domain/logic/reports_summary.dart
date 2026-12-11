import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../costs/domain/logic/costs.dart';
import '../../../sales/domain/entities/payment.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../sales/domain/logic/installment.dart';

enum ReportsTab { all, plan, cash }

class ReportsSummaryData {
  const ReportsSummaryData({
    required this.totalAmount,
    required this.heroLabel,
    required this.heroSub,
    required this.todayAmount,
    required this.thisMonthAmount,
    required this.remaining,
    required this.overdueAmount,
    required this.overdueCount,
    required this.bars,
  });

  final int totalAmount;
  final String heroLabel;
  final String heroSub;
  final int todayAmount;
  final int thisMonthAmount;
  final int remaining;
  final int overdueAmount;
  final int overdueCount;
  final List<MonthProfit> bars;
}

/// Hisobot ekrani uchun naqd, nasiya, bugungi, oylik va oyma-oy tushum hisob-kitoblari (sof Dart).
ReportsSummaryData buildReportsSummary({
  required List<Sale> sales,
  required List<Payment> Function(int saleId) paymentsOf,
  required Map<int, SaleSummary> summaries,
  required int overdueAmount,
  required int overdueCount,
  required ReportsTab tab,
  DateTime? now,
  List<Sale> cancelled = const [],
}) {
  final current = now ?? today();
  final months = chartMonths(ProfitPeriod.monthOf(current), current);

  bool sameDay(DateTime d) => d.year == current.year && d.month == current.month && d.day == current.day;
  bool thisMonth(DateTime d) => d.year == current.year && d.month == current.month;

  final cashSales = sales.where((x) => !x.isPlan && !x.isLegacy).toList();
  final planSales = sales.where((x) => x.isPlan && !x.isLegacy).toList();
  final cashItems = [for (final x in cashSales) (x.saleDate, x.price)];
  final planItems = [
    for (final x in planSales)
      for (final p in paymentsOf(x.id ?? -1))
        if (!p.isVoided) (p.date, p.effectiveAmount),
  ];
  // M-1: bekor qilingan sotuvlar — to'lovlari o'z sanasida kassada, mijozga qaytarilgani bekor qilingan kuni chiqim
  // (eski bekor qilishda to'lovlar void, qaytarish yo'q — hech narsa qo'shilmaydi).
  for (final x in cancelled) {
    if (x.isLegacy) continue;
    final target = x.isPlan ? planItems : cashItems;
    for (final p in paymentsOf(x.id ?? -1)) {
      if (!p.isVoided) target.add((p.date, p.effectiveAmount));
    }
    final c = x.cancel;
    if (c != null && c.refundAmount != null && c.refundAmount! > 0 && c.refundDate != null) target.add((c.refundDate!, -c.refundAmount!));
  }

  int sum(Iterable<(DateTime, int)> items, [bool Function(DateTime)? where]) =>
      items.where((e) => where == null || where(e.$1)).fold(0, (a, e) => a + e.$2);

  final planSummaries = [
    for (final x in planSales)
      if (summaries[x.id] != null) summaries[x.id]!,
  ];
  final remaining = planSummaries.fold(0, (a, x) => a + x.remaining);

  final items = switch (tab) {
    ReportsTab.all => [...cashItems, ...planItems],
    ReportsTab.plan => planItems,
    ReportsTab.cash => cashItems,
  };
  final heroLabel = switch (tab) {
    ReportsTab.all => 'Jami tushgan pul (naqd + nasiya)',
    ReportsTab.plan => 'Nasiyadan tushgan pul',
    ReportsTab.cash => 'Naqd sotuvlardan tushgan pul',
  };
  final heroSub = switch (tab) {
    ReportsTab.all => 'Naqd ${formatMoney(sum(cashItems))} · Nasiya ${formatMoney(sum(planItems))}',
    ReportsTab.plan => '${planSales.length} ta nasiya sotuv',
    ReportsTab.cash => '${cashSales.length} ta naqd sotuv',
  };

  final bars = [
    for (final m in months)
      MonthProfit(year: m.year, month: m.month, profit: sum(items, (d) => d.year == m.year && d.month == m.month)),
  ];

  return ReportsSummaryData(
    totalAmount: sum(items),
    heroLabel: heroLabel,
    heroSub: heroSub,
    todayAmount: sum(items, sameDay),
    thisMonthAmount: sum(items, thisMonth),
    remaining: remaining,
    overdueAmount: overdueAmount,
    overdueCount: overdueCount,
    bars: bars,
  );
}


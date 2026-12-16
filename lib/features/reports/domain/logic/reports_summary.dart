// "Hisobot" ekrani ko'rsatkichlari. BL-01: tushum (jami, bugun, shu oy, oyma-oy) — faqat server hisobotidan
// (`GET /reports/profit`); ilova kassani o'zi qayta hisoblamaydi. Qarz ("Ko'chadagi pul", "Kechikkan") — sotuvlardan.
import '../../../../core/utils/format.dart';
import '../../../costs/domain/logic/costs.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../sales/domain/logic/installment.dart';
import '../entities/profit_report.dart';

enum ReportsTab { all, plan, cash }

class ReportsSummaryData {
  const ReportsSummaryData({
    required this.heroLabel,
    required this.remaining,
    required this.overdueAmount,
    required this.overdueCount,
    this.totalAmount,
    this.heroSub,
    this.todayAmount,
    this.thisMonthAmount,
    this.bars,
  });

  final String heroLabel;

  /// Tushum ko'rsatkichlari: null — server hisoboti yo'q (yuklanmoqda yoki xato), raqam ko'rsatilmaydi.
  final int? totalAmount;
  final String? heroSub;
  final int? todayAmount;
  final int? thisMonthAmount;
  final List<MonthProfit>? bars;

  final int remaining;
  final int overdueAmount;
  final int overdueCount;
}

/// [all] — butun davr hisoboti, [today] — bugungi (`from = to = bugun`); null — hali yo'q yoki xato.
ReportsSummaryData buildReportsSummary({
  required ProfitReport? all,
  required ProfitReport? today,
  required List<Sale> sales,
  required Map<int, SaleSummary> summaries,
  required int overdueAmount,
  required int overdueCount,
  required ReportsTab tab,
  required DateTime now,
}) {
  int received(ProfitCash c) => switch (tab) {
    ReportsTab.all => c.received,
    ReportsTab.plan => c.planSales.received,
    ReportsTab.cash => c.cashSales.received,
  };
  int monthReceived(ProfitMonth m) => switch (tab) {
    ReportsTab.all => m.received,
    ReportsTab.plan => m.planReceived,
    ReportsTab.cash => m.cashReceived,
  };

  final remaining = [
    for (final x in sales)
      if (x.isPlan && !x.isLegacy && summaries[x.id] != null) summaries[x.id]!.remaining,
  ].fold(0, (a, v) => a + v);

  return ReportsSummaryData(
    heroLabel: switch (tab) {
      ReportsTab.all => 'Jami tushgan pul (naqd + nasiya)',
      ReportsTab.plan => 'Nasiyadan tushgan pul',
      ReportsTab.cash => 'Naqd sotuvlardan tushgan pul',
    },
    totalAmount: all == null ? null : received(all.cash),
    heroSub: all == null
        ? null
        : switch (tab) {
            ReportsTab.all => 'Naqd ${formatMoney(all.cash.cashSales.received)} · Nasiya ${formatMoney(all.cash.planSales.received)}',
            ReportsTab.plan => '${all.cash.planSales.soldCount} ta nasiya sotuv',
            ReportsTab.cash => '${all.cash.cashSales.soldCount} ta naqd sotuv',
          },
    todayAmount: today == null ? null : received(today.cash),
    thisMonthAmount: all == null ? null : monthReceived(all.monthOf(now.year, now.month)),
    bars: all == null
        ? null
        : [
            for (final m in chartMonths(ProfitPeriod.monthOf(now), now))
              MonthProfit(year: m.year, month: m.month, profit: monthReceived(all.monthOf(m.year, m.month))),
          ],
    remaining: remaining,
    overdueAmount: overdueAmount,
    overdueCount: overdueCount,
  );
}

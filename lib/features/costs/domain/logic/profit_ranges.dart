// BL-01: "Foyda" bo'limi qaysi davrlarni serverdan so'raydi (vebdagi `ProfitPage` bilan bir xil):
//  - oy rejimi — bitta so'rov: tanlangan oygacha 6 oy (diagramma + shu oy ko'rsatkichlari `by_month` dan);
//  - yil rejimi — bitta so'rov: yil jami + oylari;
//  - "Hammasi" — ikkita: butun davr jami + oxirgi 12 oy diagrammasi.
import '../../../reports/domain/entities/profit_report.dart';
import 'costs.dart';

/// Ko'rsatkichlar so'raladigan davr.
ReportRange profitMainRange(ProfitPeriod period) => switch (period.mode) {
  ProfitMode.month => monthsRange(period, 6),
  ProfitMode.year => ReportRange.year(period.year),
  ProfitMode.all => const ReportRange.all(),
};

/// Diagramma so'raladigan davr (oy va yil rejimida — [profitMainRange] ning o'zi).
ReportRange profitChartRange(ProfitPeriod period, DateTime now) =>
    period.mode == ProfitMode.all ? monthsRange(ProfitPeriod.monthOf(now), 12) : profitMainRange(period);

/// [last] oyi bilan tugaydigan [count] oy.
ReportRange monthsRange(ProfitPeriod last, int count) {
  final first = last.shift(1 - count);
  return ReportRange(from: DateTime(first.year, first.month), to: DateTime(last.year, last.month + 1, 0));
}

/// Tanlangan davr ko'rsatkichlari: oy rejimida — `by_month` dagi o'sha oy (faoliyat bo'lmasa nollar), aks holda — jami.
ProfitFigures periodFigures(ProfitReport report, ProfitPeriod period) =>
    period.mode == ProfitMode.month ? report.monthOf(period.year, period.month).figures : report.totals;

/// Diagramma ustunlari: har oy sof foydasi (serverdan; faoliyatsiz oy — 0).
List<MonthProfit> chartBars(ProfitReport? report, ProfitPeriod period, DateTime now) => [
  for (final m in chartMonths(period, now))
    MonthProfit(year: m.year, month: m.month, profit: report?.monthOf(m.year, m.month).figures.netProfit ?? 0),
];

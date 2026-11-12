import 'package:avtohisob/features/reports/domain/logic/reports_summary.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/domain/logic/installment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 10);
  final cashSale = Sale(
    id: 1,
    carId: 10,
    buyerName: 'Ali',
    type: SaleType.cash,
    saleDate: now,
    price: 12000,
    downPayment: 12000,
    createdAt: now,
  );
  final planSale = Sale(
    id: 2,
    carId: 11,
    buyerName: 'Vali',
    type: SaleType.plan,
    saleDate: DateTime(2026, 10, 5),
    price: 15000,
    downPayment: 5000,
    months: 5,
    monthlyPayment: 2000,
    lastPayment: 2000,
    financed: 10000,
    firstDueDate: DateTime(2026, 11, 5),
    createdAt: DateTime(2026, 10, 5),
  );
  final planPayments = [
    Payment(id: 1, saleId: 2, amount: 5000, date: DateTime(2026, 10, 5), kind: PaymentKind.down),
    Payment(id: 2, saleId: 2, amount: 2000, date: now, kind: PaymentKind.installment),
    Payment(id: 3, saleId: 2, amount: 999, date: now, kind: PaymentKind.installment, isVoided: true, voidedAt: now),
  ];

  test('buildReportsSummary aggregates all, plan, and cash tabs accurately', () {
    final summaries = {2: summarizeSale(planSale, planPayments, asOf: now)};

    final all = buildReportsSummary(
      sales: [cashSale, planSale],
      paymentsOf: (id) => id == 2 ? planPayments : const [],
      summaries: summaries,
      overdueAmount: 500,
      overdueCount: 1,
      tab: ReportsTab.all,
      now: now,
    );
    expect(all.totalAmount, 12000 + 7000);
    expect(all.todayAmount, 12000 + 2000);
    expect(all.thisMonthAmount, 12000 + 2000);
    expect(all.remaining, 8000);
    expect(all.overdueAmount, 500);
    expect(all.overdueCount, 1);

    final cash = buildReportsSummary(
      sales: [cashSale, planSale],
      paymentsOf: (id) => id == 2 ? planPayments : const [],
      summaries: summaries,
      overdueAmount: 500,
      overdueCount: 1,
      tab: ReportsTab.cash,
      now: now,
    );
    expect(cash.totalAmount, 12000);
    expect(cash.todayAmount, 12000);

    final plan = buildReportsSummary(
      sales: [cashSale, planSale],
      paymentsOf: (id) => id == 2 ? planPayments : const [],
      summaries: summaries,
      overdueAmount: 500,
      overdueCount: 1,
      tab: ReportsTab.plan,
      now: now,
    );
    expect(plan.totalAmount, 7000);
    expect(plan.todayAmount, 2000);
  });
}


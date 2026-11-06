import 'package:avtosavdo/features/sales/domain/entities/sale.dart';
import 'package:avtosavdo/features/sales/domain/logic/insights.dart';
import 'package:avtosavdo/features/sales/domain/logic/installment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dueInOneDay finds sales with next installment due tomorrow', () {
    final now = DateTime(2026, 3, 20);
    final sale = Sale(
      id: 2,
      carId: 1,
      buyerName: 'Y',
      type: SaleType.plan,
      saleDate: DateTime(2026, 2, 20),
      price: 100000000,
      downPayment: 40000000,
      months: 6,
      firstDueDate: DateTime(2026, 3, 21), // exactly 1 day after March 20
      monthlyPayment: 10000000,
      lastPayment: 10000000,
      financed: 60000000,
      createdAt: DateTime(2026, 2, 20),
    );
    final summaries = {2: summarizeSale(sale, const [], asOf: now)};
    final list = dueInOneDay([sale], summaries, asOf: now);
    expect(list.length, 1);
    expect(list.first.id, 2);
  });
}

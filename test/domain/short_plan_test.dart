import 'package:avtosavdo/features/sales/domain/entities/sale.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Sale sale(SaleType type, int months) => Sale(
        carId: 1,
        buyerName: 'Ali Valiyev',
        type: type,
        saleDate: DateTime(2026, 10, 1),
        price: 6900,
        downPayment: type == SaleType.cash ? 6900 : 1500,
        months: months,
        createdAt: DateTime(2026, 10, 1),
      );

  test('naqd sotuv Naqd guruhida', () {
    expect(sale(SaleType.cash, 0).isCashLike, isTrue);
  });

  test('1–3 oylik ham nasiya: Nasiya guruhida', () {
    expect(sale(SaleType.plan, 1).isCashLike, isFalse);
    expect(sale(SaleType.plan, 3).isCashLike, isFalse);
  });

  test('uzoq muddatli nasiya — Nasiya guruhida', () {
    expect(sale(SaleType.plan, 4).isCashLike, isFalse);
    expect(sale(SaleType.plan, 12).isCashLike, isFalse);
  });
}

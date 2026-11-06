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

  test('3 oygacha nasiya ham Naqd guruhida', () {
    expect(sale(SaleType.plan, 1).isCashLike, isTrue);
    expect(sale(SaleType.plan, 3).isCashLike, isTrue);
  });

  test('3 oydan uzoq nasiya — Nasiya guruhida', () {
    expect(sale(SaleType.plan, 4).isCashLike, isFalse);
    expect(sale(SaleType.plan, 12).isCashLike, isFalse);
  });
}

import 'package:avtohisob/core/utils/dates.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/domain/logic/installment.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kelgusi oylar va yillarda hisob-kitob buzilmasligini tekshiradi:
/// oy oxiri (31-sana), yil almashishi, kabisa yili, uzoq muddat va kechikish kunlari.
Sale _plan({required DateTime saleDate, required DateTime firstDue, required int price, int down = 0, required int months}) {
  final plan = calculatePlan(price: price, downPayment: down, months: months, ratePercent: 0);
  return Sale(
    id: 1,
    carId: 1,
    buyerName: 'Sinov Mijoz',
    type: SaleType.plan,
    saleDate: saleDate,
    price: price,
    downPayment: down,
    months: months,
    firstDueDate: firstDue,
    monthlyPayment: plan.monthly,
    lastPayment: plan.lastMonthly,
    financed: plan.financed,
    createdAt: saleDate,
  );
}

Payment _pay(DateTime date, int amount) => Payment(saleId: 1, date: date, amount: amount, kind: PaymentKind.installment);

void main() {
  test('31-sana: qisqa oylarda oyning oxirgi kuniga suriladi, keyingi oyda yana 31 ga qaytadi', () {
    final sale = _plan(saleDate: DateTime(2026, 12, 1), firstDue: DateTime(2026, 12, 31), price: 120000000, months: 4);
    expect(
      [for (var i = 1; i <= 4; i++) sale.dueDate(i)],
      [DateTime(2026, 12, 31), DateTime(2027, 1, 31), DateTime(2027, 2, 28), DateTime(2027, 3, 31)],
    );
  });

  test('kabisa yili: 2028-fevral 29 kun', () {
    final sale = _plan(saleDate: DateTime(2027, 12, 30), firstDue: DateTime(2028, 1, 30), price: 60000000, months: 3);
    expect(sale.dueDate(2), DateTime(2028, 2, 29));
    expect(sale.dueDate(3), DateTime(2028, 3, 30));
  });

  test('yil almashishi: kechikish kunlari to‘g‘ri sanaladi', () {
    final sale = _plan(saleDate: DateTime(2026, 11, 20), firstDue: DateTime(2026, 12, 20), price: 100000000, months: 10);
    final s = summarizeSale(sale, const [], asOf: DateTime(2027, 1, 5));
    expect(s.isOverdue, isTrue);
    expect(s.overdueDays, 16); // 20-dekabrdan 5-yanvargacha
    expect(s.schedule.where((e) => e.state == InstallmentState.overdue).length, 1);
  });

  test('to‘lov kunining o‘zida kechikkan emas, ertasiga kechikadi', () {
    final sale = _plan(saleDate: DateTime(2027, 2, 1), firstDue: DateTime(2027, 3, 1), price: 30000000, months: 3);
    expect(summarizeSale(sale, const [], asOf: DateTime(2027, 3, 1)).isOverdue, isFalse);
    expect(summarizeSale(sale, const [], asOf: DateTime(2027, 3, 2)).overdueDays, 1);
  });

  test('uzoq muddat (120 oy): jadval to‘liq, summa aniq yopiladi, oxirgi to‘lov 10 yildan keyin', () {
    final sale = _plan(saleDate: DateTime(2026, 10, 19), firstDue: DateTime(2026, 11, 19), price: 1234567890, down: 4567890, months: 120);
    final s = summarizeSale(sale, const [], asOf: DateTime(2026, 10, 19));
    expect(s.schedule.length, 120);
    expect(s.schedule.fold(0, (a, e) => a + e.amount), sale.financed);
    expect(s.schedule.last.dueDate, DateTime(2036, 10, 19));

    // Hamma pul to'lansa — yopiladi.
    final paid = summarizeSale(sale, [
      Payment(saleId: 1, date: DateTime(2026, 10, 19), amount: sale.downPayment, kind: PaymentKind.down),
      _pay(DateTime(2026, 10, 19), sale.financed),
    ], asOf: DateTime(2030, 1, 1));
    expect(paid.isClosed, isTrue);
    expect(paid.isOverdue, isFalse);
  });

  test('bir necha oydan keyin: qisman to‘lovlar FIFO bo‘yicha eng eski oyni yopadi', () {
    final sale = _plan(saleDate: DateTime(2027, 6, 10), firstDue: DateTime(2027, 7, 10), price: 60000000, months: 6);
    final s = summarizeSale(sale, [_pay(DateTime(2027, 8, 1), 15000000)], asOf: DateTime(2027, 10, 15));
    // Har oy 10 mln: 1-oy to'langan, 2-oyga 5 mln, 3- va 4-oy hali yo'q.
    expect(s.schedule[0].state, InstallmentState.paid);
    expect(s.schedule[1].covered, 5000000);
    expect(s.schedule[1].state, InstallmentState.overdue);
    expect(s.schedule[2].state, InstallmentState.overdue);
    expect(s.overdueAmount, 5000000 + 10000000 + 10000000); // 2-oy qoldig'i, 3-oy, 4-oy (10-oktabr)
    expect(s.overdueDays, daysBetween(DateTime(2027, 8, 10), DateTime(2027, 10, 15)));
  });
}

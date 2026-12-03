import 'package:avtohisob/core/error/app_failure.dart';
import 'package:avtohisob/core/utils/dates.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/domain/logic/installment.dart';
import 'package:avtohisob/features/sales/domain/usecases/sales_usecases.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  group('1. To‘lov taqsimoti va FIFO (previewPaymentDistribution)', () {
    test('Qisman to‘lov: 300 USD oylik to‘lovga 200 USD to‘lansa, 100 USD qoldiq qoladi', () {
      final sale = Sale(
        id: 1,
        carId: 10,
        buyerName: 'Alisher',
        type: SaleType.plan,
        saleDate: DateTime(2026, 1, 1),
        price: 3600,
        downPayment: 0,
        months: 12,
        firstDueDate: DateTime(2026, 2, 1),
        monthlyPayment: 300,
        lastPayment: 300,
        financed: 3600,
        currency: 'USD',
        createdAt: DateTime(2026, 1, 1),
      );

      final summary = summarizeSale(sale, const [], asOf: DateTime(2026, 2, 1));
      final allocations = previewPaymentDistribution(sale: sale, summary: summary, paymentAmount: 200);

      expect(allocations.length, 1);
      expect(allocations.first.label, contains('1-oy to‘lovi'));
      expect(allocations.first.amount, 200);
      expect(allocations.first.isFullyCovered, false);
    });

    test('Oldindan to‘lov: 300 USD oylik to‘lovga 500 USD to‘lansa, 300 shu oyga, 200 keyingi oyga yoziladi', () {
      final sale = Sale(
        id: 2,
        carId: 11,
        buyerName: 'Bobur',
        type: SaleType.plan,
        saleDate: DateTime(2026, 1, 1),
        price: 3600,
        downPayment: 0,
        months: 12,
        firstDueDate: DateTime(2026, 2, 1),
        monthlyPayment: 300,
        lastPayment: 300,
        financed: 3600,
        currency: 'USD',
        createdAt: DateTime(2026, 1, 1),
      );

      final summary = summarizeSale(sale, const [], asOf: DateTime(2026, 2, 1));
      final allocations = previewPaymentDistribution(sale: sale, summary: summary, paymentAmount: 500);

      expect(allocations.length, 2);
      expect(allocations[0].label, contains('1-oy to‘lovi'));
      expect(allocations[0].amount, 300);
      expect(allocations[0].isFullyCovered, true);

      expect(allocations[1].label, contains('2-oy to‘lovi'));
      expect(allocations[1].amount, 200);
      expect(allocations[1].isFullyCovered, false);
    });

    test('Oldingi kechikkan to‘lov mavjud bo‘lsa, to‘lov avval kechikkanini yopadi', () {
      final sale = Sale(
        id: 3,
        carId: 12,
        buyerName: 'Sardor',
        type: SaleType.plan,
        saleDate: DateTime(2026, 1, 1),
        price: 3600,
        downPayment: 0,
        months: 12,
        firstDueDate: DateTime(2026, 2, 1),
        monthlyPayment: 300,
        lastPayment: 300,
        financed: 3600,
        currency: 'USD',
        createdAt: DateTime(2026, 1, 1),
      );

      // asOf = 2026-02-15: 1-oy to'lovi (2026-02-01) kechikkan, 2-oy (2026-03-01) esa kelgusi
      final summary = summarizeSale(sale, const [], asOf: DateTime(2026, 2, 15));
      expect(summary.isOverdue, true);
      expect(summary.overdueAmount, 300);

      final allocations = previewPaymentDistribution(sale: sale, summary: summary, paymentAmount: 400);

      expect(allocations.length, 2);
      expect(allocations[0].isOverdue, true);
      expect(allocations[0].label, contains('Kechikkan 1-oy to‘lovi'));
      expect(allocations[0].amount, 300);
      expect(allocations[0].isFullyCovered, true);

      expect(allocations[1].amount, 100);
      expect(allocations[1].isOverdue, false);
    });

    test('Naqd sotuvdagi qarz taqsimotda "Qarz" qatori bo‘lib chiqadi (veb bilan bir xil)', () {
      final sale = Sale(
        id: 9,
        carId: 19,
        buyerName: 'Dilshod',
        type: SaleType.cash,
        saleDate: DateTime(2026, 3, 1),
        price: 5000,
        downPayment: 5000,
        currency: 'USD',
        createdAt: DateTime(2026, 3, 1),
      );
      final payments = [Payment(id: 1, saleId: 9, date: DateTime(2026, 3, 1), amount: 3000, kind: PaymentKind.cash, currency: 'USD')];
      final summary = summarizeSale(sale, payments, asOf: DateTime(2026, 3, 2));
      expect(summary.remaining, 2000);

      final allocations = previewPaymentDistribution(sale: sale, summary: summary, paymentAmount: 2000);
      expect(allocations, hasLength(1));
      expect(allocations.single.label, 'Qarz');
      expect(allocations.single.amount, 2000);
    });
  });

  group('2. Kelishilgan va amalda olingan boshlang‘ich to‘lov (downShortfall)', () {
    test('Boshlang‘ich to‘lov kelishilganidan kam olinsa, qoldiq qarz bo‘lib saqlanadi', () {
      final sale = Sale(
        id: 4,
        carId: 13,
        buyerName: 'Jasur',
        type: SaleType.plan,
        saleDate: DateTime(2026, 1, 1),
        price: 10000,
        downPayment: 3000, // kelishilgan
        actualDownPayment: 1000, // amalda olingan
        months: 10,
        firstDueDate: DateTime(2026, 2, 1),
        monthlyPayment: 700,
        lastPayment: 700,
        financed: 7000,
        currency: 'USD',
        createdAt: DateTime(2026, 1, 1),
      );

      // Faqat amalda olingan 1000 USD kassaga tushgan
      final payments = [Payment(id: 1, saleId: 4, date: DateTime(2026, 1, 1), amount: 1000, kind: PaymentKind.down, currency: 'USD')];

      // Sotuv kuni qoldiq hali kechikkan emas
      final sameDay = summarizeSale(sale, payments, asOf: DateTime(2026, 1, 1));
      expect(sameDay.overdueAmount, 0);
      expect(sameDay.downShortfallOverdue, false);

      // Sotuv kunidan keyin qoldiq kechikkan (backend va veb bilan bir xil), kechikish sotuv kunidan sanaladi
      final before = summarizeSale(sale, payments, asOf: DateTime(2026, 1, 5));
      expect(before.total, 10000);
      expect(before.paid, 1000);
      expect(before.remaining, 9000); // 7000 grafik + 2000 boshlang'ich qoldig'i
      expect(before.downShortfall, 2000);
      expect(before.overdueAmount, 2000);
      expect(before.downShortfallOverdue, true);
      expect(before.overdueDays, 4);

      // Birinchi oylik to'lov kuni ham o'tdi: 2000 qoldiq + 700 (1-oy) kechikkan
      final after = summarizeSale(sale, payments, asOf: DateTime(2026, 2, 5));
      expect(after.downShortfallOverdue, true);
      expect(after.overdueAmount, 2700);
      expect(after.overdueDays, 35);
    });

    test('To‘lov taqsimoti avvalgi to‘lovlar yopgan qoldiqni qayta ko‘rsatmaydi', () {
      final sale = Sale(
        id: 5,
        carId: 14,
        buyerName: 'Azizbek',
        type: SaleType.plan,
        saleDate: DateTime(2026, 9, 1),
        price: 135000000,
        downPayment: 35000000,
        actualDownPayment: 20000000, // 15 mln qoldiq
        months: 10,
        firstDueDate: DateTime(2026, 10, 1),
        monthlyPayment: 10000000,
        lastPayment: 10000000,
        financed: 100000000,
        createdAt: DateTime(2026, 9, 1),
      );
      final payments = [
        Payment(id: 1, saleId: 5, date: DateTime(2026, 9, 1), amount: 20000000, kind: PaymentKind.down),
        Payment(id: 2, saleId: 5, date: DateTime(2026, 9, 5), amount: 10000000, kind: PaymentKind.installment),
      ];
      final summary = summarizeSale(sale, payments, asOf: DateTime(2026, 9, 10));
      expect(summary.downShortfall, 5000000);

      final allocations = previewPaymentDistribution(sale: sale, summary: summary, paymentAmount: 10000000);
      expect(allocations.length, 2);
      expect(allocations[0].label, 'Boshlang‘ich to‘lov qoldig‘i');
      expect(allocations[0].amount, 5000000);
      expect(allocations[0].isFullyCovered, true);
      expect(allocations[0].isOverdue, true); // sotuv kuni (1-sentabr) o'tgan
      expect(allocations[1].label, contains('1-oy to‘lovi'));
      expect(allocations[1].amount, 5000000);

      // Ko'rsatilgan taqsimot haqiqiy hisob bilan bir xil
      final afterPay = summarizeSale(sale, [
        ...payments,
        Payment(id: 3, saleId: 5, date: DateTime(2026, 9, 10), amount: 10000000, kind: PaymentKind.installment),
      ], asOf: DateTime(2026, 9, 10));
      expect(afterPay.downShortfall, 0);
      expect(afterPay.schedule.first.covered, 5000000);
    });
  });

  group('3. To‘lovni bekor qilish (VoidPayment) va audit', () {
    test('To‘lov bekor qilinganda izsiz o‘chmaydi, isVoided bo‘ladi va qarz qayta tiklanadi', () async {
      final store = FakeStore();
      final addPayment = AddPayment(store);
      final voidPayment = VoidPayment(store);

      final carId = await store.addCar(testCar(id: 1, price: 10000));
      final sale = Sale(
        id: 1,
        carId: carId,
        buyerName: 'Otabek',
        type: SaleType.plan,
        saleDate: DateTime(2026, 1, 1),
        price: 10000,
        downPayment: 2000,
        months: 8,
        firstDueDate: DateTime(2026, 2, 1),
        monthlyPayment: 1000,
        lastPayment: 1000,
        financed: 8000,
        currency: 'USD',
        createdAt: DateTime(2026, 1, 1),
      );
      final saleId = await store.createSale(
        sale,
        Payment(saleId: 1, date: DateTime(2026, 1, 1), amount: 2000, kind: PaymentKind.down, currency: 'USD'),
      );

      // 1000 USD oylik to'lov kiritildi
      await addPayment(saleId: saleId, amount: 1000, date: DateTime(2026, 2, 1), currency: 'USD');

      var payments = await store.getPaymentsOf(saleId);
      expect(payments.length, 2);
      var summary = summarizeSale(sale, payments);
      expect(summary.paid, 3000);
      expect(summary.remaining, 7000);

      // 1000 USD lik to'lov xato deb bekor qilindi
      final installmentPayment = payments.firstWhere((p) => p.kind == PaymentKind.installment);
      await voidPayment(payment: installmentPayment, reason: 'Mijoz qaytib oldi', voidedBy: 'Admin');

      payments = await store.getPaymentsOf(saleId);
      final voided = payments.firstWhere((p) => p.id == installmentPayment.id);
      expect(voided.isVoided, true);
      expect(voided.voidReason, contains('Mijoz qaytib oldi'));
      expect(voided.voidReason, contains('Admin'));

      // summarizeSale voided to'lovni hisobga olmaydi, qarz tiklanadi
      summary = summarizeSale(sale, payments);
      expect(summary.paid, 2000);
      expect(summary.remaining, 8000);
    });

    test('Boshlang‘ich to‘lovni bekor qilish taqiqlanadi', () async {
      final store = FakeStore();
      final voidPayment = VoidPayment(store);

      final downPayment = Payment(id: 99, saleId: 1, date: DateTime(2026, 1, 1), amount: 2000, kind: PaymentKind.down);

      expect(
        () => voidPayment(payment: downPayment, reason: 'Xato'),
        throwsA(isA<AppFailure>().having((e) => e.message, 'message', contains('Boshlang‘ich to‘lovni bekor qilib bo‘lmaydi'))),
      );
    });
  });

  group('5. Valyuta va yaxlitlash aniqligi (calculatePlan & plannedSchedule)', () {
    test('USD bo‘yicha oylik to‘lov butun sonlarda teng taqsimlanadi va yig‘indisi shartnomaga teng bo‘ladi', () {
      // 14500 USD ni 24 oyga bo'lganda
      final plan = calculatePlan(price: 15000, downPayment: 500, months: 24, ratePercent: 0, currency: 'USD');
      expect(plan.financed, 14500);
      expect(plan.monthly, 604); // 14500 ~/ 24 = 604
      expect(plan.lastMonthly, 608); // 14500 - (604 * 23) = 608

      final schedule = plannedSchedule(plan: plan, months: 24, firstDue: DateTime(2026, 3, 1));
      final totalFromSchedule = schedule.fold(0, (sum, p) => sum + p.amount);
      expect(totalFromSchedule, 14500);
      expect(schedule.last.balanceAfter, 0);
    });

    test('31-sanadagi to‘lov fevral oyida oyning oxirgi kuniga (28 yoki 29) to‘g‘ri suriladi', () {
      final date = DateTime(2026, 1, 31);
      final nextMonth = addMonths(date, 1);
      expect(nextMonth, DateTime(2026, 2, 28)); // 2026 kabisa emas
    });
  });

  group('6. Qarzdan ortiq to‘lovni bloklash', () {
    test('Qoldiq qarzdan ko‘p summa kiritilsa AddPayment xato beradi', () async {
      final store = FakeStore();
      final addPayment = AddPayment(store);

      final carId = await store.addCar(testCar(id: 1, price: 1000));
      final sale = Sale(
        id: 1,
        carId: carId,
        buyerName: 'Nodir',
        type: SaleType.plan,
        saleDate: DateTime(2026, 1, 1),
        price: 1000,
        downPayment: 200,
        months: 2,
        firstDueDate: DateTime(2026, 2, 1),
        monthlyPayment: 400,
        lastPayment: 400,
        financed: 800,
        currency: 'USD',
        createdAt: DateTime(2026, 1, 1),
      );
      final saleId = await store.createSale(
        sale,
        Payment(saleId: 1, date: DateTime(2026, 1, 1), amount: 200, kind: PaymentKind.down, currency: 'USD'),
      );

      // Qoldiq qarz 800 USD, 900 USD kiritilsa rad etiladi
      expect(
        () => addPayment(saleId: saleId, amount: 900, date: DateTime(2026, 2, 1), currency: 'USD'),
        throwsA(isA<AppFailure>().having((e) => e.message, 'message', contains('Summa qarzdan ko‘p'))),
      );
    });
  });
}

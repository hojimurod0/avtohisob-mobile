import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/cars/domain/logic/car_validation.dart';
import 'package:avtohisob/features/sales/domain/logic/installment.dart';
import 'package:avtohisob/features/reminders/domain/logic/reminders.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

Sale _plan({DateTime? firstDue, int price = 100000000, int down = 40000000, int months = 6}) {
  final plan = calculatePlan(price: price, downPayment: down, months: months, ratePercent: 0);
  return Sale(
    id: 1,
    carId: 1,
    buyerName: 'Azizbek',
    type: SaleType.plan,
    saleDate: DateTime(2026, 1, 10),
    price: price,
    downPayment: down,
    months: months,
    firstDueDate: firstDue,
    monthlyPayment: plan.monthly,
    lastPayment: plan.lastMonthly,
    financed: plan.financed,
    createdAt: DateTime(2026, 1, 10),
  );
}

void main() {
  group('oyma-oy jadval', () {
    test('qoldiq foizsiz teng bo‘linadi, yaxlitlash qoldig‘i oxirgi oyga', () {
      final plan = calculatePlan(price: 100000000, downPayment: 30000000, months: 3, ratePercent: 0);
      final rows = plannedSchedule(plan: plan, months: 3, firstDue: DateTime(2026, 2, 5), saleDate: DateTime(2026, 1, 5));
      expect(rows.map((r) => r.amount), [23333000, 23333000, 23334000]);
      expect(rows.fold(0, (s, r) => s + r.amount), 70000000);
      expect(rows.map((r) => r.dueDate), [DateTime(2026, 2, 5), DateTime(2026, 3, 5), DateTime(2026, 4, 5)]);
      expect(rows.last.balanceAfter, 0);
    });

    test('31-sanadan boshlangan to‘lov qisqa oylarda oy oxiriga tushadi', () {
      final plan = calculatePlan(price: 4000000, downPayment: 0, months: 3, ratePercent: 0);
      final rows = plannedSchedule(plan: plan, months: 3, firstDue: DateTime(2026, 1, 31), saleDate: DateTime(2025, 12, 31));
      expect(rows.map((r) => r.dueDate), [DateTime(2026, 1, 31), DateTime(2026, 2, 28), DateTime(2026, 3, 31)]);
    });

    test('shartnomada tanlangan birinchi to‘lov sanasi grafikda ishlatiladi', () {
      final sale = _plan(firstDue: DateTime(2026, 1, 25));
      final summary = summarizeSale(sale, const [], asOf: DateTime(2026, 1, 20));
      expect(summary.schedule.first.dueDate, DateTime(2026, 1, 25));
      expect(summary.schedule[1].dueDate, DateTime(2026, 2, 25));
    });

    test('eski shartnomalar (sanasiz) sotuvdan bir oy keyin boshlanadi', () {
      final summary = summarizeSale(_plan(), const [], asOf: DateTime(2026, 1, 20));
      expect(summary.schedule.first.dueDate, DateTime(2026, 2, 10));
    });
  });

  group('mashina tekshiruvi', () {
    test('nomi va narxi majburiy', () {
      final errors = validateCar(Car(model: ' ', price: -1, createdAt: DateTime(2026)));
      expect(errors.keys, containsAll([CarField.model, CarField.price]));
      // Sotish narxi ixtiyoriy: 0 — belgilanmagan.
      expect(validateCar(Car(model: 'Cobalt', price: 0, createdAt: DateTime(2026))), isEmpty);
    });

    test('omborda bir xil raqam bo‘lmaydi, sotilgani hisobga olinmaydi', () {
      final stock = testCar(id: 1, plate: '01 A 123 BC');
      final sold = Car(id: 2, model: 'X', price: 1, plate: '01 B 999 CC', status: CarStatus.sold, createdAt: DateTime(2026));
      expect(validateCar(testCar(plate: '01a123bc'), others: [stock]).keys, [CarField.plate]);
      expect(validateCar(testCar(plate: '01 B 999 CC'), others: [sold]), isEmpty);
    });
  });

  group('eslatmalar', () {
    const settings = ReminderSettings(hour: 9, minute: 0);

    test('to‘lov kuni ertalab eslatma, o‘tib ketgan vaqtga qo‘yilmaydi', () {
      final sale = _plan(firstDue: DateTime(2026, 2, 5));
      final now = DateTime(2026, 2, 5, 10, 0);
      final reminders = planReminders(
        sales: [sale],
        summaries: {1: summarizeSale(sale, const [], asOf: now)},
        settings: settings,
        now: now,
      );
      // 5-fevral 09:00 o'tib ketgan; keyingi to'lov 5-mart — 14 kunlik oynadan tashqarida.
      expect(reminders, isEmpty);
    });

    test('to‘lov kuni uchun ism va summa bilan xabar', () {
      final sale = _plan(firstDue: DateTime(2026, 2, 5));
      final now = DateTime(2026, 2, 1, 12);
      final reminders = planReminders(
        sales: [sale],
        summaries: {1: summarizeSale(sale, const [], asOf: now)},
        settings: settings,
        now: now,
      );
      expect(reminders.single.at, DateTime(2026, 2, 5, 9));
      expect(reminders.single.body, contains('Azizbek'));
    });

    test('kechikkanlar haqida yaqin kunlarda har kuni eslatiladi', () {
      final sale = _plan(firstDue: DateTime(2026, 1, 15));
      final now = DateTime(2026, 2, 1, 8);
      final reminders = planReminders(
        sales: [sale],
        summaries: {1: summarizeSale(sale, const [], asOf: now)},
        settings: settings,
        now: now,
      );
      expect(reminders.length, overdueReminderDays);
      expect(reminders.first.title, 'Azizbekning to‘lovi kechikyapti');
      expect(reminders.first.body, contains('kun'));
    });

    test('to‘langan oy uchun eslatma yo‘q, o‘chirilgan bo‘lsa umuman yo‘q', () {
      final sale = _plan(firstDue: DateTime(2026, 2, 5));
      final paid = [Payment(id: 9, saleId: 1, date: DateTime(2026, 2, 1), amount: 10000000, kind: PaymentKind.installment)];
      final now = DateTime(2026, 2, 1, 12);
      final summaries = {1: summarizeSale(sale, paid, asOf: now)};
      expect(planReminders(sales: [sale], summaries: summaries, settings: settings, now: now), isEmpty);
      expect(
        planReminders(
          sales: [sale],
          summaries: {1: summarizeSale(sale, const [], asOf: now)},
          settings: settings.copyWith(enabled: false),
          now: now,
        ),
        isEmpty,
      );
    });
  });
}

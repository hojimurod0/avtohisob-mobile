import 'package:avtohisob/core/utils/format.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/domain/logic/installment.dart';
import 'package:avtohisob/features/sales/domain/logic/sale_edit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shartnomani tahrirlash (O-2): veb `saleEdit.test.ts` bilan bir xil holatlar va natijalar.
void main() {
  final asOf = DateTime(2026, 12, 10);
  Payment pay(PaymentKind kind, int amount, [int id = 0]) =>
      Payment(id: id, saleId: 1, date: DateTime(2026, 6, 1), amount: amount, kind: kind, currency: 'USD');

  // Nasiya: $15 000, boshlang'ich $3 000, 12 oy, 01.07.2026 dan; 6 oy ($6 000) to'langan.
  final sale = Sale(
    id: 1,
    carId: 1,
    buyerName: 'Ali Valiyev',
    buyerPhone: '+998901234567',
    type: SaleType.plan,
    saleDate: DateTime(2026, 6, 1),
    price: 15000,
    downPayment: 3000,
    months: 12,
    firstDueDate: DateTime(2026, 7, 1),
    monthlyPayment: 1000,
    lastPayment: 1000,
    financed: 12000,
    currency: 'USD',
    createdAt: DateTime(2026, 6, 1),
  );
  final payments = [pay(PaymentKind.down, 3000), for (var n = 1; n <= 6; n++) pay(PaymentKind.installment, 1000, n)];
  final cash = Sale(
    id: 2,
    carId: 2,
    buyerName: 'Vali Aliyev',
    type: SaleType.cash,
    saleDate: DateTime(2026, 6, 1),
    price: 9000,
    downPayment: 0,
    currency: 'USD',
    createdAt: DateTime(2026, 6, 1),
  );
  SaleEditForm form([SaleEditForm Function(SaleEditForm f)? edit]) => (edit ?? (f) => f)(SaleEditForm.fromSale(sale));

  test('forma hozirgi qiymatlar bilan ochiladi va o‘zgarmasa so‘rov bo‘sh', () {
    final f = form();
    expect([f.phone, f.price, f.down, f.actualDown, f.months, f.rows], ['901234567', 15000, 3000, null, 12, null]);
    expect(f.firstDue, DateTime(2026, 7, 1));
    expect(buildSalePatch(sale, f), isEmpty);
  });

  test('faqat o‘zgargan maydonlar yuboriladi; telefon server formatida', () {
    final f = form((f) => f.copyWith(price: 13500, phone: '931112233', months: 10));
    expect(buildSalePatch(sale, f), {'price': 13500, 'buyer_phone': '+998931112233', 'months': 10});
  });

  test('narx tuzatilsa: to‘lovlar saqlanadi, oylik qayta hisoblanadi, 6 oy to‘langanligicha qoladi', () {
    final r = previewSaleEdit(sale, form((f) => f.copyWith(price: 13500)), payments, asOf: asOf);
    expect([r.sale.financed, r.sale.monthlyPayment, r.sale.lastPayment], [10500, 875, 875]);
    expect([r.summary.total, r.summary.paid, r.summary.remaining, r.summary.paidMonths], [13500, 9000, 4500, 6]);
    expect([r.summary.schedule[6].covered, r.summary.schedule[6].state], [750, InstallmentState.partial]);
  });

  test('amalda olingan boshlang‘ich tuzatilsa — boshlang‘ich to‘lov yozuvi ham tenglashadi', () {
    final r = previewSaleEdit(sale, form((f) => f.copyWith(actualDown: () => 2000)), payments, asOf: asOf);
    expect(r.payments.firstWhere((p) => p.kind == PaymentKind.down).amount, 2000);
    expect(r.summary.paid, 8000);
    expect(r.summary.downShortfall, 1000);
  });

  test('yangi shartlar to‘langanga teng — qarz yopiladi; naqd sotuvda naqd to‘lov ham yangi narxga teng', () {
    expect(previewSaleEdit(sale, form((f) => f.copyWith(price: 9000)), payments, asOf: asOf).summary.isClosed, isTrue);
    final c = previewSaleEdit(cash, SaleEditForm.fromSale(cash).copyWith(price: 8500), [pay(PaymentKind.cash, 9000)], asOf: asOf);
    expect([c.summary.total, c.summary.paid, c.summary.remaining], [8500, 8500, 0]);
  });

  test('rad etish: to‘langanidan kam jami, amalda > kelishilgan, sana chegarasi, jadval yig‘indisi', () {
    Map<String, String> v(SaleEditForm Function(SaleEditForm f) edit) => validateSaleEdit(sale, form(edit), payments);
    expect(
      v((f) => f.copyWith(price: 8000))['total'],
      'Yangi shartnoma summasi (${formatMoney(8000)}) allaqachon to‘langan summadan (${formatMoney(9000)}) kam bo‘lishi mumkin emas',
    );
    expect(v((f) => f.copyWith(actualDown: () => 3500))['actualDown'], isNotNull);
    expect(v((f) => f.copyWith(down: 15000))['down'], isNotNull);
    expect(v((f) => f.copyWith(months: 0))['months'], isNotNull);
    expect(v((f) => f.copyWith(firstDue: DateTime(2026, 6, 1)))['firstDue'], 'Birinchi to‘lov sanasi sotuv kunidan keyin bo‘lishi kerak');
    expect(v((f) => f.copyWith(firstDue: DateTime(2026, 9, 2)))['firstDue'], 'Birinchi to‘lov sotuvdan 3 oy ichida bo‘lishi kerak');
    final badRows = <ScheduleRow>[(dueDate: DateTime(2026, 7, 1), amount: 5000), (dueDate: DateTime(2026, 8, 1), amount: 6000)];
    expect(v((f) => f.copyWith(rows: () => badRows))['rows'], contains('qoldiqqa'));
    expect(v((f) => f.copyWith(buyerName: ' '))['buyer'], isNotNull);
    expect(v((f) => f.copyWith(price: 14000)), isEmpty);
  });

  test('qo‘lda jadval: almashtirilsa jadval yuboriladi; teng bo‘lishga qaytilsa — bo‘sh jadval, muddat va sana', () {
    final rows = <ScheduleRow>[(dueDate: DateTime(2026, 7, 1), amount: 6000), (dueDate: DateTime(2026, 8, 1), amount: 6000)];
    expect(buildSalePatch(sale, form((f) => f.copyWith(rows: () => rows))), {
      'schedule': [
        {'due_date': '2026-07-01', 'amount': 6000},
        {'due_date': '2026-08-01', 'amount': 6000},
      ],
      'months': 2,
      'first_due_date': '2026-07-01',
    });
    final custom = Sale(
      id: 1,
      carId: 1,
      buyerName: 'Ali Valiyev',
      buyerPhone: '+998901234567',
      type: SaleType.plan,
      saleDate: DateTime(2026, 6, 1),
      price: 15000,
      downPayment: 3000,
      months: 2,
      firstDueDate: DateTime(2026, 7, 1),
      financed: 12000,
      customSchedule: rows,
      currency: 'USD',
      createdAt: DateTime(2026, 6, 1),
    );
    final back = SaleEditForm.fromSale(custom).copyWith(rows: () => null, months: 12);
    expect(buildSalePatch(custom, back), {'schedule': <Object>[], 'months': 12, 'first_due_date': '2026-07-01'});
  });
}

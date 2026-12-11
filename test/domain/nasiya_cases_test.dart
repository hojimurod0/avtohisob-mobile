import 'dart:convert';
import 'dart:io';

import 'package:avtohisob/core/utils/dates.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/domain/logic/installment.dart';
import 'package:flutter_test/flutter_test.dart';

// Umumiy nasiya jadvali (O-7 to'lov kuni, M-2 boshlang'ich kamomadi). Backend `nasiya-cases.spec.ts`
// va veb `nasiyaCases.test.ts` aynan shu jadvalni (asl nusxa: backend/test/fixtures/nasiya-cases.json) tekshiradi.

DateTime? _d(Object? v) {
  if (v == null) return null;
  final p = (v as String).split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String _s(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

PaymentKind _kind(String k) => switch (k) {
      'down' => PaymentKind.down,
      'cash' => PaymentKind.cash,
      _ => PaymentKind.installment,
    };

void main() {
  final table = json.decode(File('test/fixtures/nasiya_cases.json').readAsStringSync()) as Map<String, dynamic>;

  group('Umumiy nasiya jadvali — to‘lov sanalari (O-7)', () {
    for (final c in (table['dueDates'] as List).cast<Map<String, dynamic>>()) {
      test(c['name'] as String, () {
        final saleDate = _d(c['saleDate'])!;
        final firstDue = _d(c['firstDueDate']);
        final months = c['months'] as int;
        final expected = (c['expected'] as List).cast<String>();

        expect(paymentDayOf(saleDate, firstDue), c['paymentDay']);
        expect(dueDates(saleDate, firstDue, months).map(_s).toList(), expected);

        // Sotish formasidagi reja (forma birinchi sanani doim beradi) va saqlangan shartnoma ham xuddi shu sanalar.
        final plan = calculatePlan(price: 1000000, downPayment: 0, months: months, ratePercent: 0, currency: 'USD');
        final planned = plannedSchedule(plan: plan, months: months, firstDue: firstDue ?? _d(expected.first)!, saleDate: saleDate);
        expect(planned.map((p) => _s(p.dueDate)).toList(), expected);

        final sale = Sale(
          id: 1,
          carId: 1,
          buyerName: 'Ali',
          type: SaleType.plan,
          saleDate: saleDate,
          price: 1000000,
          downPayment: 0,
          months: months,
          firstDueDate: firstDue,
          monthlyPayment: plan.monthly,
          lastPayment: plan.lastMonthly,
          financed: plan.financed,
          currency: 'USD',
          createdAt: saleDate,
        );
        expect([for (var i = 1; i <= months; i++) _s(sale.dueDate(i))], expected);
      });
    }
  });

  group('Umumiy nasiya jadvali — qarz holati (M-2)', () {
    for (final c in (table['summaries'] as List).cast<Map<String, dynamic>>()) {
      test(c['name'] as String, () {
        final s = c['sale'] as Map<String, dynamic>;
        final price = s['price'] as int;
        final down = s['downPayment'] as int;
        final months = s['months'] as int;
        final plan = calculatePlan(price: price, downPayment: down, months: months, ratePercent: 0, currency: 'USD');
        final sale = Sale(
          id: 1,
          carId: 1,
          buyerName: 'Ali',
          type: s['type'] == 'plan' ? SaleType.plan : SaleType.cash,
          saleDate: _d(s['saleDate'])!,
          price: price,
          downPayment: down,
          actualDownPayment: s['actualDownPayment'] as int?,
          months: months,
          firstDueDate: _d(s['firstDueDate']),
          monthlyPayment: plan.monthly,
          lastPayment: plan.lastMonthly,
          financed: plan.financed,
          currency: 'USD',
          createdAt: _d(s['saleDate'])!,
        );
        var id = 0;
        final payments = [
          for (final p in (c['payments'] as List).cast<Map<String, dynamic>>())
            Payment(
              id: ++id,
              saleId: 1,
              date: _d(p['date'])!,
              amount: p['amount'] as int,
              kind: _kind(p['kind'] as String),
              currency: 'USD',
            ),
        ];

        final sum = summarizeSale(sale, payments, asOf: _d(c['today']));
        expect({
          'total': sum.total,
          'paid': sum.paid,
          'remaining': sum.remaining,
          'overdueAmount': sum.overdueAmount,
          'overdueDays': sum.overdueDays,
          'isOverdue': sum.isOverdue,
          'downPaymentLeft': sum.downShortfall,
          'paidMonths': sum.paidMonths,
          'nextDueDate': sum.next == null ? null : _s(sum.next!.dueDate),
          'states': sum.schedule.map((e) => e.state.name).toList(),
        }, c['expected']);

        final allocate = c['allocate'] as Map<String, dynamic>?;
        if (allocate != null) {
          final got = previewPaymentDistribution(sale: sale, summary: sum, paymentAmount: allocate['amount'] as int).map((a) {
            final m = RegExp(r'(\d+)-oy').firstMatch(a.label);
            return m != null
                ? {'kind': 'month', 'number': int.parse(m.group(1)!), 'amount': a.amount, 'isOverdue': a.isOverdue}
                : {'kind': 'down', 'amount': a.amount, 'isOverdue': a.isOverdue};
          }).toList();
          expect(got, allocate['expected']);
        }
      });
    }
  });
}

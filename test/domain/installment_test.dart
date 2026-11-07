import 'package:avtosavdo/core/utils/dates.dart';
import 'package:avtosavdo/core/utils/format.dart';
import 'package:avtosavdo/features/sales/domain/entities/payment.dart';
import 'package:avtosavdo/features/sales/domain/entities/sale.dart';
import 'package:avtosavdo/features/sales/domain/logic/installment.dart';
import 'package:flutter_test/flutter_test.dart';

Sale _sale({int price = 12000000, int down = 0, int months = 12, double rate = 0}) {
  final plan = calculatePlan(price: price, downPayment: down, months: months, ratePercent: rate);
  return Sale(
    id: 1,
    carId: 1,
    buyerName: 'Test',
    type: SaleType.plan,
    saleDate: DateTime(2026, 1, 10),
    price: price,
    downPayment: down,
    months: months,
    ratePercent: rate,
    monthlyPayment: plan.monthly,
    lastPayment: plan.lastMonthly,
    financed: plan.financed,
    createdAt: DateTime(2026, 1, 10),
  );
}

Payment _pay(int amount, DateTime date, [PaymentKind kind = PaymentKind.installment]) =>
    Payment(saleId: 1, date: date, amount: amount, kind: kind);

void main() {
  group('calculatePlan', () {
    test('schedule adds up exactly to the financed amount', () {
      final plan = calculatePlan(price: 78000000, downPayment: 25000000, months: 12, ratePercent: 10);
      expect(plan.remainder, 53000000);
      expect(plan.markup, 5300000);
      expect(plan.monthly * 11 + plan.lastMonthly, plan.financed);
      expect(plan.total, 25000000 + plan.financed);
    });

    test('rounds monthly down to 1000 and puts the rest on the last month', () {
      final plan = calculatePlan(price: 53000000, downPayment: 0, months: 12, ratePercent: 0);
      expect(plan.monthly, 4416000);
      expect(plan.lastMonthly, 4424000);
    });

    test('full down payment leaves nothing financed', () {
      final plan = calculatePlan(price: 10000000, downPayment: 10000000, months: 6, ratePercent: 20);
      expect(plan.financed, 0);
      expect(plan.monthly, 0);
    });
  });

  group('addMonths', () {
    test('clamps to the last day of shorter months', () {
      expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
      expect(addMonths(DateTime(2026, 1, 31), 2), DateTime(2026, 3, 31));
      expect(addMonths(DateTime(2026, 11, 15), 3), DateTime(2027, 2, 15));
    });
  });

  test('dollar-scale plan splits evenly instead of rounding to 1000', () {
    // 10 000 lik mashina, 5 000 boshlang'ich, qolgani 3 oyga.
    final plan = calculatePlan(price: 10000, downPayment: 5000, months: 3, ratePercent: 0);
    expect(plan.monthly, 1666);
    expect(plan.lastMonthly, 1668);
    expect(plan.monthly * 2 + plan.lastMonthly, 5000);

    final two = calculatePlan(price: 10000, downPayment: 5000, months: 2, ratePercent: 0);
    expect(two.monthly, 2500);
    expect(two.lastMonthly, 2500);
  });

  group('summarizeSale', () {
    test('a partial payment fills installments in order', () {
      final summary = summarizeSale(_sale(), [_pay(1500000, DateTime(2026, 2, 10))], asOf: DateTime(2026, 3, 20));
      expect(summary.schedule[0].state, InstallmentState.paid);
      expect(summary.schedule[1].state, InstallmentState.overdue);
      expect(summary.schedule[1].covered, 500000);
      expect(summary.overdueAmount, 500000);
      expect(summary.overdueDays, 10);
      expect(summary.remaining, 10500000);
      expect(summary.next?.number, 2);
    });

    test('a partial payment keeps the month open until it is fully paid', () {
      // Muddatidan oldin oylikning yarmi to'landi: 1-oy ochiq qoladi, navbat 2-oyga o'tmaydi.
      final half = summarizeSale(_sale(), [_pay(500000, DateTime(2026, 2, 1))], asOf: DateTime(2026, 2, 5));
      expect(half.schedule[0].state, InstallmentState.partial);
      expect(half.next?.number, 1);
      expect(half.next?.left, 500000);
      expect(half.paidMonths, 0);

      // Qolgani to'langach oy yopiladi va navbat 2-oyga o'tadi.
      final closed = summarizeSale(_sale(), [
        _pay(500000, DateTime(2026, 2, 1)),
        _pay(500000, DateTime(2026, 2, 4)),
      ], asOf: DateTime(2026, 2, 5));
      expect(closed.schedule[0].state, InstallmentState.paid);
      expect(closed.next?.number, 2);
    });

    test('an installment due today is not overdue yet', () {
      final summary = summarizeSale(_sale(), const [], asOf: DateTime(2026, 2, 10));
      expect(summary.isOverdue, isFalse);
      expect(summary.schedule.first.state, InstallmentState.upcoming);
    });

    test('down payment counts toward the total but not toward installments', () {
      final sale = _sale(price: 20000000, down: 8000000);
      final summary = summarizeSale(sale, [_pay(8000000, DateTime(2026, 1, 10), PaymentKind.down)], asOf: DateTime(2026, 2, 11));
      expect(summary.paid, 8000000);
      expect(summary.remaining, 12000000);
      expect(summary.overdueAmount, sale.monthlyPayment);
    });

    test('closed when everything is paid', () {
      final summary = summarizeSale(_sale(), [_pay(12000000, DateTime(2026, 1, 20))], asOf: DateTime(2027, 6, 1));
      expect(summary.isClosed, isTrue);
      expect(summary.paidMonths, 12);
      expect(summary.isOverdue, isFalse);
    });
  });

  group('format', () {
    test('money uses spaces between thousands', () {
      expect(formatMoneyPlain(1234567), '1 234 567');
      expect(formatMoney(1234567), r'$1 234 567');
      expect(formatMoney(-200), r'-$200');
      expect(parseMoney('1 234 567 so‘m'), 1234567);
    });

    test('formatMln displays millions cleanly without unnecessary zeros', () {
      expect(formatMln(130000000), '130 mln');
      expect(formatMln(135500000), '135,5 mln');
      expect(formatMln(135250000), '135,25 mln');
      expect(formatMln(80000000, withSuffix: false), '80 mln');
      expect(formatMln(500000), r'$500 000');
    });
  });
}

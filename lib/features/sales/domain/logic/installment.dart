import 'dart:math' as math;

import '../../../../core/utils/dates.dart';
import '../entities/payment.dart';
import '../entities/sale.dart';

class PlanResult {
  const PlanResult({
    required this.remainder,
    required this.markup,
    required this.financed,
    required this.monthly,
    required this.lastMonthly,
    required this.total,
  });

  final int remainder;
  final int markup;
  final int financed;
  final int monthly;
  final int lastMonthly;
  final int total;
}

int roundTo(double value, int step) => (value / step).round() * step;

PlanResult calculatePlan({
  required int price,
  required int downPayment,
  required int months,
  required double ratePercent,
  String currency = 'UZS',
}) {
  final remainder = math.max(0, price - downPayment);
  if (months <= 0 || remainder == 0) {
    return PlanResult(remainder: remainder, markup: 0, financed: remainder, monthly: 0, lastMonthly: 0, total: downPayment + remainder);
  }
  // So'mda (oyiga million va undan ko'p) oylik 1 000 ga pastga yaxlitlanadi. Dollarda va kichik summalarda —
  // butun songa: oylar teng bo'ladi, faqat oxirgi oy bir necha birlik farq qiladi
  // (5 000 / 3 → 1 666, 1 666, 1 668 — 1 000, 1 000, 3 000 emas).
  final somScale = currency != 'USD' && remainder / months >= 1000000;
  final markup = somScale
      ? roundTo(remainder * ratePercent / 100 * months / 12, 1000)
      : (remainder * ratePercent / 100 * months / 12).round();
  final financed = remainder + markup;
  final monthly = somScale ? (financed / months / 1000).floor() * 1000 : financed ~/ months;
  final lastMonthly = financed - monthly * (months - 1);
  return PlanResult(
    remainder: remainder,
    markup: markup,
    financed: financed,
    monthly: monthly,
    lastMonthly: lastMonthly,
    total: downPayment + financed,
  );
}

enum InstallmentState { paid, partial, overdue, upcoming }

class ScheduleItem {
  const ScheduleItem({required this.number, required this.dueDate, required this.amount, required this.covered, required this.state});

  final int number;
  final DateTime dueDate;
  final int amount;
  final int covered;
  final InstallmentState state;

  int get left => amount - covered;
}

class SaleSummary {
  const SaleSummary({
    required this.total,
    required this.paid,
    required this.remaining,
    required this.schedule,
    required this.overdueAmount,
    required this.overdueDays,
    required this.next,
    required this.paidMonths,
    this.downShortfall = 0,
    this.downShortfallOverdue = false,
  });

  final int total;
  final int paid;
  final int remaining;
  final List<ScheduleItem> schedule;
  final int overdueAmount;
  final int overdueDays;
  final ScheduleItem? next;
  final int paidMonths;

  /// Boshlang'ich to'lovning hali to'lanmagan qismi (kelishilgandan kam olingan bo'lsa).
  /// Keyingi to'lov avval shuni yopadi, so'ng jadvaldagi oylarni.
  final int downShortfall;

  /// Boshlang'ich to'lov qoldig'ining muddati (sotuv kuni) o'tganmi.
  final bool downShortfallOverdue;

  bool get isClosed => remaining == 0;

  bool get isOverdue => overdueAmount > 0;

  double get progress => total == 0 ? 1 : (paid / total).clamp(0, 1).toDouble();
}

SaleSummary summarizeSale(Sale sale, List<Payment> payments, {DateTime? asOf}) {
  final now = dateOnly(asOf ?? DateTime.now());
  var downPaid = 0;
  var installmentPaid = 0;
  var cashPaid = 0;

  for (final payment in payments) {
    if (payment.isVoided) continue;
    final amount = payment.effectiveAmount;
    switch (payment.kind) {
      case PaymentKind.down:
        downPaid += amount;
        break;
      case PaymentKind.installment:
        installmentPaid += amount;
        break;
      case PaymentKind.cash:
        cashPaid += amount;
        break;
    }
  }

  final paid = downPaid + installmentPaid + cashPaid;
  final total = sale.contractTotal;
  final remaining = math.max(0, total - paid);

  // Boshlang'ich to'lov qisman yoki keyin berilishi kelishilgan bo'lsa:
  final rawShortfall = (sale.isPlan && sale.actualDownPayment != null) ? math.max(0, sale.downPayment - sale.actualDownPayment!) : 0;
  final extraDownPaid = (sale.actualDownPayment != null) ? math.max(0, downPaid - sale.actualDownPayment!) : 0;
  final remainingShortfall = math.max(0, rawShortfall - extraDownPaid);
  final coveredFromInstallment = math.min(installmentPaid, remainingShortfall);
  var credit = math.max(0, installmentPaid - coveredFromInstallment);
  final unpaidShortfall = remainingShortfall - coveredFromInstallment;

  final schedule = <ScheduleItem>[];
  var overdueAmount = 0;
  DateTime? firstOverdue;
  ScheduleItem? next;

  // Boshlang'ich to'lov qoldig'i sotuv kunida berilishi kerak edi: ertasidan kechikkan
  // (backend `sale-summary` va veb `installment.ts` bilan bir xil — qarzdorlar va xabarlar ham shunday).
  final saleDay = dateOnly(sale.saleDate);
  final shortfallOverdue = unpaidShortfall > 0 && sale.isPlan && saleDay.isBefore(now);
  if (shortfallOverdue) {
    overdueAmount += unpaidShortfall;
    firstOverdue = saleDay;
  }

  if (sale.isPlan) {
    for (var i = 1; i <= sale.months; i++) {
      final amount = sale.installmentAmount(i);
      final due = sale.dueDate(i);
      final covered = math.min(amount, credit);
      credit -= covered;
      final InstallmentState state;
      if (covered >= amount) {
        state = InstallmentState.paid;
      } else if (due.isBefore(now)) {
        state = InstallmentState.overdue;
      } else if (covered > 0) {
        state = InstallmentState.partial;
      } else {
        state = InstallmentState.upcoming;
      }
      final item = ScheduleItem(number: i, dueDate: due, amount: amount, covered: covered, state: state);
      schedule.add(item);
      if (state == InstallmentState.overdue) {
        overdueAmount += amount - covered;
        firstOverdue ??= due;
      }
      if (next == null && state != InstallmentState.paid) next = item;
    }
  }

  return SaleSummary(
    total: total,
    paid: paid,
    remaining: remaining,
    schedule: schedule,
    overdueAmount: overdueAmount,
    overdueDays: firstOverdue == null ? 0 : daysBetween(firstOverdue, now),
    next: next,
    paidMonths: schedule.where((e) => e.state == InstallmentState.paid).length,
    downShortfall: unpaidShortfall,
    downShortfallOverdue: shortfallOverdue,
  );
}

/// To'lov taqsimoti elementi.
class PaymentAllocation {
  const PaymentAllocation({required this.label, required this.amount, required this.isOverdue, required this.isFullyCovered});

  final String label;
  final int amount;
  final bool isOverdue;
  final bool isFullyCovered;

  /// Ekrandagi yozuv: qarz to'liq yopilmasa — "3-oy to'lovi (qisman)" (vebdagidek).
  String get displayLabel => isFullyCovered ? label : '$label (qisman)';
}

/// To'lov qabul qilinishidan oldin pul qaysi oylarga qanday taqsimlanishini ko'rsatadi.
List<PaymentAllocation> previewPaymentDistribution({required Sale sale, required SaleSummary summary, required int paymentAmount}) {
  if (paymentAmount <= 0) return const [];
  var available = paymentAmount;
  final allocations = <PaymentAllocation>[];

  // 1. Agar boshlang'ich to'lov qoldig'i bo'lsa (avvalgi to'lovlar yopgan qismi ayirilgan — summarizeSale bilan bir xil)
  final downShortfall = summary.downShortfall;
  if (downShortfall > 0) {
    final allocated = math.min(available, downShortfall);
    available -= allocated;
    allocations.add(
      PaymentAllocation(
        label: 'Boshlang‘ich to‘lov qoldig‘i',
        amount: allocated,
        isOverdue: summary.downShortfallOverdue,
        isFullyCovered: allocated == downShortfall,
      ),
    );
  }

  // 2. Jadvaldagi oylar (FIFO tartibida: avval kechikkanlar, so'ng joriy va kelgusi)
  for (final item in summary.schedule) {
    if (available <= 0) break;
    if (item.left <= 0) continue;
    final allocated = math.min(available, item.left);
    available -= allocated;
    final overduePrefix = item.state == InstallmentState.overdue ? 'Kechikkan ' : '';
    allocations.add(
      PaymentAllocation(
        label: '$overduePrefix${item.number}-oy to‘lovi',
        amount: allocated,
        isOverdue: item.state == InstallmentState.overdue,
        isFullyCovered: allocated == item.left,
      ),
    );
  }

  // 3. Naqd sotuvda qolgan qarz (veb bilan bir xil).
  if (!sale.isPlan && available > 0) {
    allocations.add(PaymentAllocation(label: 'Qarz', amount: available, isOverdue: false, isFullyCovered: true));
  }

  return allocations;
}

/// Sotishdan oldin ko'rsatiladigan oyma-oy grafik.
class PlannedPayment {
  const PlannedPayment({required this.number, required this.dueDate, required this.amount, required this.balanceAfter});

  final int number;
  final DateTime dueDate;
  final int amount;

  /// Shu to'lovdan keyin qoladigan qarz.
  final int balanceAfter;
}

List<PlannedPayment> plannedSchedule({required PlanResult plan, required int months, required DateTime firstDue}) {
  if (months <= 0 || plan.financed <= 0) return const [];
  var balance = plan.financed;
  final result = <PlannedPayment>[];
  for (var i = 1; i <= months; i++) {
    final amount = i == months ? plan.lastMonthly : plan.monthly;
    balance -= amount;
    result.add(PlannedPayment(number: i, dueDate: addMonths(firstDue, i - 1), amount: amount, balanceAfter: balance));
  }
  return result;
}

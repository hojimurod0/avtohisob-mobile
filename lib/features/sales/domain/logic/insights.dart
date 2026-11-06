import '../../../../core/utils/format.dart';
import '../../../../core/utils/dates.dart';
import '../entities/sale.dart';
import 'installment.dart';

/// 60 kundan ko'p turgan mashina "uzoq turib qoldi" deb belgilanadi.
const staleStockDays = 60;

/// Bugun to'lov kuni kelgan (lekin kechikmagan) shartnomalar.
List<Sale> dueToday(List<Sale> sales, Map<int, SaleSummary> summaries, {DateTime? asOf}) {
  final now = dateOnly(asOf ?? DateTime.now());
  return sales.where((s) => summaries[s.id]?.next?.dueDate == now).toList();
}

/// To'lov muddatiga aynan 1 kun qolgan shartnomalar (ertaga to'lashi kerak bo'lganlar).
List<Sale> dueInOneDay(List<Sale> sales, Map<int, SaleSummary> summaries, {DateTime? asOf}) {
  final now = dateOnly(asOf ?? DateTime.now());
  return sales.where((s) {
    final summary = summaries[s.id];
    if (summary == null || summary.isClosed || summary.isOverdue) return false;
    final next = summary.next;
    if (next == null) return false;
    return daysBetween(now, next.dueDate) == 1;
  }).toList();
}

/// Kechikkan shartnomalar, eng uzoq kechikkani birinchi.
List<Sale> overdueSales(List<Sale> sales, Map<int, SaleSummary> summaries) {
  final list = sales.where((s) => summaries[s.id]?.isOverdue ?? false).toList();
  list.sort((a, b) => summaries[b.id]!.overdueDays.compareTo(summaries[a.id]!.overdueDays));
  return list;
}

/// Mijozga yuboriladigan tayyor eslatma xabari.
String reminderText(Sale sale, SaleSummary summary) {
  const curr = '';
  if (summary.isOverdue) {
    return 'Assalomu alaykum, ${sale.buyerName}. Avtomobil bo‘yicha ${formatMoney(summary.overdueAmount)} $curr to‘lovingiz '
        '${summary.overdueDays} kun kechikdi. Iltimos, to‘lovni amalga oshirishingizni so‘raymiz.';
  }
  final next = summary.next;
  if (next == null) return '';
  return 'Assalomu alaykum, ${sale.buyerName}. Eslatma: ${next.dueDate.day}.${next.dueDate.month}.${next.dueDate.year} kuni '
      '${formatMoney(next.left)} $curr navbatdagi to‘lov muddati.';
}

import 'dart:math' as math;

DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

DateTime today() => dateOnly(DateTime.now());

DateTime addMonths(DateTime date, int months) {
  final firstOfTarget = DateTime(date.year, date.month + months, 1);
  final lastDay = DateTime(firstOfTarget.year, firstOfTarget.month + 1, 0).day;
  return DateTime(firstOfTarget.year, firstOfTarget.month, math.min(date.day, lastDay));
}

/// Oydagi kunlar soni (`month` 1..12).
int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// `date` oyidan `months` oy keyingi oyning `day`-kuni (oy qisqa bo'lsa — oxirgi kuni).
DateTime monthDayClamped(DateTime date, int months, int day) {
  final first = DateTime(date.year, date.month + months, 1);
  return DateTime(first.year, first.month, math.min(day, daysInMonth(first.year, first.month)));
}

/// Nasiyaning oylik to'lov kuni (O-7) — backend `helpers/due-dates.ts` va veb `dates.ts` bilan bir xil:
/// birinchi sana yo'q → sotuv kuni; birinchi sana sotuv kunining qisqa oyga qisilgani (31.01 → 28.02) → sotuv kuni;
/// aks holda → birinchi sananing kuni.
int paymentDayOf(DateTime saleDate, DateTime? firstDue) {
  final saleDay = saleDate.day;
  if (firstDue == null) return saleDay;
  final fd = firstDue.day;
  return fd < saleDay && fd == daysInMonth(firstDue.year, firstDue.month) ? saleDay : fd;
}

/// Teng oylik jadval sanalari: birinchi sana oyidan har oy to'lov kuni bilan (31.01 → 28.02, 31.03, 30.04 …).
List<DateTime> dueDates(DateTime saleDate, DateTime? firstDue, int months) {
  if (months <= 0) return const [];
  final first = dateOnly(firstDue ?? addMonths(saleDate, 1));
  final day = paymentDayOf(saleDate, firstDue);
  return [for (var i = 0; i < months; i++) monthDayClamped(first, i, day)];
}

int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

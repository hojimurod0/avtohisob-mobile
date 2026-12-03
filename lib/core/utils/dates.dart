import 'dart:math' as math;

DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

DateTime today() => dateOnly(DateTime.now());

DateTime addMonths(DateTime date, int months) {
  final firstOfTarget = DateTime(date.year, date.month + months, 1);
  final lastDay = DateTime(firstOfTarget.year, firstOfTarget.month + 1, 0).day;
  return DateTime(firstOfTarget.year, firstOfTarget.month, math.min(date.day, lastDay));
}

int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

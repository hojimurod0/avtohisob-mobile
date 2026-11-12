import 'package:equatable/equatable.dart';

import '../logic/costs.dart';

/// Umumiy xarajat turlari (saytdagi ro'yxat bilan bir xil).
const overheadCategories = ['Ijara', 'Xodimlar oyligi', 'Reklama', 'Kommunal to‘lovlar', 'Soliq', 'Aloqa va internet', 'Boshqa'];

/// Umumiy xarajat (ijara, oylik maosh, reklama...): bitta sanaga yozilgan summa. Serverda saqlanadi (`/overheads`).
class Overhead extends Equatable {
  const Overhead({required this.id, required this.date, required this.category, this.note = '', required this.amount});

  final String id;
  final DateTime date;
  final String category;
  final String note;
  final int amount;

  @override
  List<Object?> get props => [id, date, category, note, amount];
}

/// Davrga tushgan umumiy xarajatlar yig'indisi.
int overheadFor(ProfitPeriod period, List<Overhead> items) {
  var total = 0;
  for (final o in items) {
    if (period.contains(o.date)) total += o.amount;
  }
  return total;
}

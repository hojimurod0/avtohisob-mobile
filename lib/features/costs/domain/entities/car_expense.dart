import 'package:equatable/equatable.dart';

import '../logic/costs.dart' show isPurchaseTitle;

/// Mashinaga qilingan xarajat (ta'mir, bo'yoq, hujjat...).
/// Mashina olingan narxi ham shu ko'rinishda saqlanadi — sarlavhasi [purchaseExpenseTitle].
class CarExpense extends Equatable {
  const CarExpense({required this.id, required this.carId, required this.date, required this.title, required this.amount});

  /// Serverdagi identifikator (o'zgarishsiz, `DELETE /expenses/:id` uchun).
  final String id;
  final int carId;
  final DateTime date;
  final String title;

  /// Summa dollarda.
  final int amount;

  /// "Mashina olingan narxi" yozuvi (oddiy xarajat emas).
  bool get isPurchase => isPurchaseTitle(title);

  @override
  List<Object?> get props => [id, carId, date, title, amount];
}

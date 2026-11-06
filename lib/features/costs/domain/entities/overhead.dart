import 'package:equatable/equatable.dart';

/// Umumiy (mashinaga bog'lanmagan) xarajat: ijara, oylik, reklama va h.k.
/// Foydaga to'langan oyida qo'shiladi.
class Overhead extends Equatable {
  const Overhead({required this.id, required this.date, required this.category, this.note = '', required this.amount});

  final String id;
  final DateTime date;
  final String category;
  final String note;

  /// Summa dollarda.
  final int amount;

  @override
  List<Object?> get props => [id, date, category, note, amount];
}

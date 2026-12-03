import '../../../../core/network/json_parsers.dart';
import '../../domain/entities/overhead.dart';

/// `GET /overheads` va `POST /overheads` javobidagi umumiy xarajat.
abstract final class OverheadDto {
  static Overhead fromJson(Map<String, dynamic> json) => Overhead(
    id: strFrom(json['id']),
    date: dateFrom(json['date']),
    category: strFrom(json['category']).trim(),
    note: strFrom(json['note']).trim(),
    amount: intFrom(json['amount']),
  );

  /// `POST /overheads` so'rov tanasi.
  static Map<String, dynamic> request({required DateTime date, required String category, required String note, required int amount}) => {
    'date': apiDate(date),
    'category': category,
    'note': note,
    'amount': amount,
  };

  /// `Overhead` obyektini JSON xaritasiga aylantirish.
  static Map<String, dynamic> toJson(Overhead item) => {
    'id': item.id,
    'date': apiDate(item.date),
    'category': item.category,
    'note': item.note,
    'amount': item.amount,
  };
}

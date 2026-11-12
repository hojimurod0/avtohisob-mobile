import '../../../../core/utils/format.dart';
import '../../../cars/domain/entities/car.dart';
import '../../../sales/domain/entities/sale.dart';

/// Mijozlar ro'yxatida qidiruv: ism, telefon, mashina modeli, yili, davlat raqami, pasport va JShShIR.
bool matchesClientQuery({required String query, required Sale sale, required Car? car}) {
  if (query.isEmpty) return true;
  final q = query.toLowerCase();
  final compact = q.replaceAll(' ', '');
  final digits = query.replaceAll(RegExp(r'\D'), '');
  return sale.buyerName.toLowerCase().contains(q) ||
      (digits.isNotEmpty && sale.buyerPhone.replaceAll(RegExp(r'\D'), '').contains(digits)) ||
      (digits.length >= 4 && sale.passportPinfl.contains(digits)) ||
      (compact.length >= 3 && sale.passportNumber.toLowerCase().contains(compact)) ||
      (car?.model.toLowerCase().contains(q) ?? false) ||
      (compact.length >= 3 && (car?.plate.toLowerCase().replaceAll(' ', '').contains(compact) ?? false));
}

/// "Yangi to'lov" oynasidagi ko'p so'zli mijoz qidiruvi ("ali cobalt", "01 a 123").
bool matchesQuickPaymentQuery({required String query, required Sale sale, required Car? car}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  final plate = normalizePlate(car?.plate ?? '');
  final phone = sale.buyerPhone.replaceAll(RegExp(r'\D'), '');
  final haystack = [
    sale.buyerName,
    car?.model ?? '',
    if (car?.year != null) '${car!.year}',
    sale.passportNumber,
    sale.note,
    sale.isPlan ? 'nasiya' : 'naqd',
  ].join(' ').toLowerCase();
  if (plate.isNotEmpty && normalizePlate(q).length >= 2 && plate.contains(normalizePlate(q))) return true;
  final digitsAll = q.replaceAll(RegExp(r'\D'), '');
  if (digitsAll.length >= 4 && phone.contains(digitsAll)) return true;
  return q.split(RegExp(r'\s+')).every((word) {
    if (haystack.contains(word)) return true;
    final w = normalizePlate(word);
    if (w.isNotEmpty && plate.contains(w)) return true;
    final d = word.replaceAll(RegExp(r'\D'), '');
    return d.length >= 3 && d.length == word.length && phone.contains(d);
  });
}


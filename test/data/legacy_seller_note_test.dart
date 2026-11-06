import 'package:avtosavdo/features/cars/data/legacy_seller_note.dart';
import 'package:avtosavdo/features/cars/data/models/car_dto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('eski izohdan ism va telefon o‘qiladi', () {
    final s = parseLegacySellerNote('Rangi oq\nKimdan olindi: Azizbek · +998 90 123 45 67');
    expect(s.name, 'Azizbek');
    expect(s.phone, '+998 90 123 45 67');
  });

  test('faqat telefon bo‘lsa ism bo‘sh qoladi', () {
    final s = parseLegacySellerNote('Kimdan olindi: +998 90 123 45 67');
    expect(s.name, '');
    expect(s.phone, '+998 90 123 45 67');
  });

  test('sotuvchi qatori bo‘lmasa — bo‘sh', () {
    final s = parseLegacySellerNote('Rangi oq');
    expect((s.name, s.phone), ('', ''));
  });

  test('serverdagi sotuvchi Car maydonlariga tushadi, izoh o‘zgarmaydi', () {
    final car = CarDto.fromJson({
      'id': 5,
      'model': 'Nexia',
      'price': 6000,
      'status': 'stock',
      'note': 'Rangi oq',
      'seller_name': ' Azizbek ',
      'seller_phone': '+998901234567',
    }).toEntity();
    expect(car.sellerName, 'Azizbek');
    expect(car.sellerPhone, '+998901234567');
    expect(car.note, 'Rangi oq');
    expect(car.hasSeller, isTrue);
  });
}

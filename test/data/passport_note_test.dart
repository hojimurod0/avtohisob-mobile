import 'package:avtosavdo/features/sales/data/models/sale_dto.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> saleJson(String note, {String pinfl = ''}) => {
  'id': 1,
  'car_id': 2,
  'buyer_name': 'Ali Valiyev',
  'buyer_phone': '+998901234567',
  'passport_photo': '',
  'passport_pinfl': pinfl,
  'type': 'cash',
  'sale_date': '2026-10-25',
  'price': 1000,
  'down_payment': 1000,
  'months': 0,
  'monthly_payment': 0,
  'last_payment': 0,
  'financed': 0,
  'note': note,
  'status': 'active',
};

void main() {
  test('saytdan izohga yozilgan pasport belgisi o‘qiladi va izohdan olib tashlanadi', () {
    final sale = SaleDto.fromJson(saleJson('Oq rang\n[[PASPORT AD1234567;50208037340059]]\n[[AVVALGI]]')).toEntity();
    expect(sale.passportNumber, 'AD1234567');
    expect(sale.passportPinfl, '50208037340059');
    expect(sale.note, 'Oq rang');
  });

  test('serverdagi maydon izohdagidan ustun', () {
    final sale = SaleDto.fromJson(saleJson('[[PASPORT AD1234567;50208037340059]]', pinfl: '61111111111111')).toEntity();
    expect(sale.passportPinfl, '61111111111111');
    expect(sale.note, '');
  });
}

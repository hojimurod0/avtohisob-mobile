import 'package:avtohisob/features/sales/domain/logic/sms_templates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Sotuvdan keyingi SMS: nasiya — narx, to‘ladi, qoldi, necha oy, har oy, 1- va oxirgi to‘lov', () {
    final text = SmsTemplates.saleConfirmation(
      buyerName: 'Abror Toshmatov',
      carModel: 'Chevrolet Cobalt',
      carPlate: '01 A 123 BC',
      isPlan: true,
      price: 140000000,
      paid: 40000000,
      remaining: 100000000,
      saleDate: DateTime(2026, 10, 18),
      months: 10,
      monthly: 10000000,
      lastMonthly: 10000000,
      firstDue: DateTime(2026, 11, 18),
      lastDue: DateTime(2027, 8, 18),
      signature: 'Avto Lux',
    );
    expect(text, contains('Hurmatli Abror!'));
    expect(text, contains('Chevrolet Cobalt (01 A 123 BC)'));
    expect(text, contains('Sotuv sanasi: 18.10.2026'));
    expect(text, contains('Mashina narxi: \$140 000 000'));
    expect(text, contains('Siz to‘ladingiz: \$40 000 000'));
    expect(text, contains('Qolgan qarz: \$100 000 000'));
    expect(text, contains('Muddat: 10 oy, har oy \$10 000 000'));
    expect(text, contains('1-to‘lov kuni: 18.11.2026'));
    expect(text, contains('Oxirgi to‘lov: 18.08.2027'));
    expect(text, endsWith('Avto Lux'));
  });

  test('Sotuvdan keyingi SMS: naqd', () {
    final text = SmsTemplates.saleConfirmation(
      buyerName: 'Dilshod',
      carModel: 'Onix',
      isPlan: false,
      price: 180000000,
      paid: 180000000,
      remaining: 0,
    );
    expect(text, contains('Mashina narxi: \$180 000 000'));
    expect(text, contains('qarzingiz yo‘q'));
    expect(text, isNot(contains('Qolgan qarz')));
  });

  test('Qarzdorga SMS: necha kun, kechikkan summa, umumiy qarz', () {
    final text = SmsTemplates.overdueWarning(
      buyerName: 'Sardor Karimov',
      carModel: 'Gentra',
      amount: 20000000,
      overdueDays: 37,
      overdueMonths: 2,
      remaining: 60000000,
    );
    expect(text, contains('Hurmatli Sardor!'));
    expect(text, contains('37 kun kechikmoqda'));
    expect(text, contains('Kechikkan summa: \$20 000 000 (2 oylik)'));
    expect(text, contains('Umumiy qolgan qarz: \$60 000 000'));
  });
}

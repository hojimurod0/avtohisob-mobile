import 'package:avtohisob/core/utils/format.dart';
import 'package:avtohisob/features/sales/domain/logic/installment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('qisman to‘lanadigan oy "(qisman)" deb yoziladi (veb bilan bir xil)', () {
    const full = PaymentAllocation(label: '2-oy to‘lovi', amount: 1500, isOverdue: false, isFullyCovered: true);
    const part = PaymentAllocation(label: '3-oy to‘lovi', amount: 500, isOverdue: false, isFullyCovered: false);
    expect(full.displayLabel, '2-oy to‘lovi');
    expect(part.displayLabel, '3-oy to‘lovi (qisman)');
  });

  test('telefon raqami ekranda bo‘laklarga ajratiladi', () {
    expect(formatPhoneNumber('+998944445566'), '+998 94 444 55 66');
    expect(formatPhoneNumber('935556677'), '+998 93 555 66 77');
  });
}

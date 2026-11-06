import 'package:avtosavdo/core/network/api_endpoints.dart';
import 'package:avtosavdo/features/auth/data/models/auth_dto.dart';
import 'package:avtosavdo/features/cars/data/models/car_dto.dart';
import 'package:avtosavdo/core/network/json_parsers.dart';
import 'package:avtosavdo/features/sales/data/models/sale_dto.dart';
import 'package:avtosavdo/features/settings/data/models/settings_dto.dart';
import 'package:avtosavdo/features/auth/domain/entities/app_user.dart';
import 'package:avtosavdo/features/cars/domain/entities/car.dart';
import 'package:avtosavdo/features/sales/domain/entities/payment.dart';
import 'package:avtosavdo/features/sales/domain/entities/sale.dart';
import 'package:avtosavdo/features/settings/domain/entities/dealer_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('json_parsers', () {
    test('pul son yoki satr bo‘lishi mumkin', () {
      expect(intFrom(310000000), 310000000);
      expect(intFrom('310000000'), 310000000);
      expect(intFrom(null), 0);
      expect(intOrNull(''), isNull);
    });

    test('sana: "YYYY-MM-DD" va UTC yarim tun bir kunga tushadi', () {
      expect(dateOrNull('2026-10-17'), DateTime(2026, 10, 17));
      expect(dateOrNull('2026-10-18T00:00:00.000Z'), DateTime(2026, 10, 18));
      expect(apiDate(DateTime(2026, 1, 5)), '2026-01-05');
    });

    test('telefon +998XXXXXXXXX ko‘rinishiga keltiriladi', () {
      expect(apiPhone('+998 90 123 45 67'), '+998901234567');
      expect(apiPhone('901234567'), '+998901234567');
      expect(apiPhone('+998 90 12'), isNull);
    });
  });

  test('AuthUserDto: access_token ustun, rol va diler', () {
    final dto = AuthUserDto.fromJson({
      'id': 1,
      'name': 'Avto Lux',
      'phone': '+998940090356',
      'role': 'owner',
      'dealership_id': 1,
      'dealership_name': 'Avto Lux',
      'token': 'T',
      'access_token': 'A',
      'refresh_token': 'R',
      'expires_in': 86400,
    });
    expect(dto.effectiveAccessToken, 'A');
    expect(dto.refreshToken, 'R');
    final user = dto.toEntity();
    expect(user.role, UserRole.owner);
    expect(user.dealershipName, 'Avto Lux');
    expect(const LoginRequestDto(phone: '+998940090356', password: '7777').toJson(), {'phone': '+998940090356', 'password': '7777'});
    // Parol almashtirish: PUT /auth/change-password {old_password, new_password} (Swagger: ChangePasswordDto).
    expect(ApiEndpoints.password, '/auth/change-password');
    expect(const ChangePasswordRequestDto(oldPassword: '7777', newPassword: '8888').toJson(), {
      'old_password': '7777',
      'new_password': '8888',
    });
  });

  test('CarDto → Car (sotilgan, xarajatlar, sana)', () {
    final car = CarDto.fromJson({
      'id': 1,
      'model': 'Kia K5 GT-Line',
      'year': 2023,
      'color': 'Oq',
      'plate': '01K505KK',
      'price': '310000000',
      'purchase_price': 290000000,
      'status': 'sold',
      'total_expenses': 3500000,
      'note': null,
      'created_at': '2026-10-18T00:00:00.000Z',
    }).toEntity();
    expect(car.status, CarStatus.sold);
    expect(car.price, 310000000);
    expect(car.note, '');
    expect(car.createdAt, DateTime(2026, 10, 18));
    // Server raqamni bo'sh joysiz qaytaradi — ilovada o'qiladigan ko'rinishda.
    expect(car.plate, '01 K 505 KK');
  });

  test('CarRequestDto: snake_case, sotuvchi har doim yuboriladi (bo‘sh — tozalanadi)', () {
    final json = CarRequestDto.fromEntity(
      Car(model: ' Cobalt ', year: 2024, plate: '01 A 123 AA', price: 140000000, createdAt: DateTime(2026)),
    ).toJson();
    expect(json, {
      'model': 'Cobalt',
      'year': 2024,
      'plate': '01A123AA',
      'price': 140000000,
      'seller_name': '',
      'seller_phone': '',
    });

    final withSeller = Car(model: 'Cobalt', year: 2024, plate: '01 A 123 AA', price: 1, createdAt: DateTime(2026));
    final json2 = CarRequestDto.fromEntity(withSeller.copyWith(sellerName: 'Azizbek', sellerPhone: '+998 90 123 45 67')).toJson();
    expect(json2['seller_name'], 'Azizbek');
    expect(json2['seller_phone'], '+998901234567');
  });

  test('CarDto: serverdagi sotuvchi (v1.6.0) ilovada ko‘rinadi', () {
    final car = CarDto.fromJson({
      'id': 5,
      'model': 'Nexia',
      'year': 2019,
      'plate': '01C333QA',
      'price': 6000,
      'status': 'sold',
      'note': '',
      'seller_name': 'Eski Sotuvchi',
      'seller_phone': '+998935556677',
    }).toEntity();
    expect(car.sellerName, 'Eski Sotuvchi');
    expect(car.sellerPhone, '+998935556677');
  });

  test('Kimdan olingani pasporti: serverdan o‘qiladi, bo‘sh bo‘lsa yuborilmaydi', () {
    final car = CarDto.fromJson({
      'id': 6,
      'model': 'Gentra',
      'plate': '01A123AA',
      'price': 1,
      'status': 'stock',
      'note': '',
      'seller_passport': 'ad1234567',
      'seller_pinfl': '31234567890123',
      'seller_passport_photo': '/cars/6/passport-photo',
      'seller_passport_photo_back': '/uploads/p2.jpg',
    }).toEntity();
    expect(car.sellerPassportNumber, 'AD1234567');
    expect(car.sellerPassportPinfl, '31234567890123');
    expect(car.sellerPassportPhoto, '/cars/6/passport-photo');
    expect(car.sellerPassportPhotoBack, '/uploads/p2.jpg');
    expect(car.hasSellerPassport, isTrue);

    final json = CarRequestDto.fromEntity(car).toJson();
    expect(json['seller_passport'], 'AD1234567');
    expect(json['seller_pinfl'], '31234567890123');
    // Rasmlar alohida (multipart) yuklanadi — JSON tanasida yo'q.
    expect(json.containsKey('seller_passport_photo'), isFalse);

    final empty = CarRequestDto.fromEntity(Car(model: 'Gentra', year: 2020, price: 1, createdAt: DateTime(2026))).toJson();
    expect(empty.containsKey('seller_passport'), isFalse);
    expect(empty.containsKey('seller_pinfl'), isFalse);
  });

  test('SaleDto: avvalgi shartnoma va qo‘lda kiritilgan jadval', () {
    final sale = SaleDto.fromJson({
      'id': 9,
      'car_id': 5,
      'buyer_name': 'Arxiv',
      'type': 'plan',
      'sale_date': '2023-01-01',
      'price': 6000,
      'down_payment': 2000,
      'months': 3,
      'first_due_date': '2023-02-01',
      'monthly_payment': 1500,
      'last_payment': 1000,
      'financed': 4000,
      'status': 'active',
      'is_legacy': true,
      'schedule': [
        {'number': 2, 'due_date': '2023-03-10', 'amount': 1500},
        {'number': 1, 'due_date': '2023-02-01', 'amount': 1500},
        {'number': 3, 'due_date': '2023-04-01', 'amount': 1000},
      ],
    }).toEntity();
    expect(sale.isLegacy, isTrue);
    expect(sale.hasCustomSchedule, isTrue);
    expect(sale.dueDate(2), DateTime(2023, 3, 10));
    expect([1, 2, 3].map(sale.installmentAmount).toList(), [1500, 1500, 1000]);
  });

  test('SaleDto: eski yozuvdagi [[AVVALGI]] va [[JADVAL]] belgilari o‘qiladi', () {
    final sale = SaleDto.fromJson({
      'id': 10,
      'car_id': 5,
      'buyer_name': 'Arxiv',
      'type': 'plan',
      'sale_date': '2023-01-01',
      'price': 3000,
      'down_payment': 1000,
      'months': 2,
      'monthly_payment': 1000,
      'last_payment': 1000,
      'financed': 2000,
      'status': 'active',
      'note': 'Izoh\n[[AVVALGI]]\n[[JADVAL 2023-02-01:1200;2023-03-01:800]]',
    }).toEntity();
    expect(sale.isLegacy, isTrue);
    expect(sale.note, 'Izoh');
    expect([1, 2].map(sale.installmentAmount).toList(), [1200, 800]);
  });

  test('SaleDto: ichki car obyekti, bekor qilingan, nasiya', () {
    final dto = SaleDto.fromJson({
      'id': 7,
      'car': {'id': 2, 'model': 'Chevrolet Cobalt', 'year': 2024, 'plate': '01 A 123 AA'},
      'buyer_name': 'Abror Toshmatov',
      'buyer_phone': '+998935554411',
      'type': 'plan',
      'sale_date': '2026-10-17',
      'price': 150000000,
      'down_payment': 30000000,
      'actual_down_payment': null,
      'months': 12,
      'first_due_date': '2026-11-17',
      'monthly_payment': 10000000,
      'last_payment': 10000000,
      'financed': 120000000,
      'status': 'active',
      'summary': {'remaining': 117500000},
    });
    final sale = dto.toEntity();
    expect(dto.isCancelled, isFalse);
    expect(sale.carId, 2);
    expect(sale.isPlan, isTrue);
    expect(sale.firstDue, DateTime(2026, 11, 17));
    expect(sale.contractTotal, 150000000);
  });

  test('SaleRequestDto: nasiya va naqd so‘rov tanasi', () {
    final plan = Sale(
      carId: 3,
      buyerName: 'Sardor',
      buyerPhone: '+998 90 123 45 67',
      type: SaleType.plan,
      saleDate: DateTime(2026, 10, 18),
      price: 340000000,
      downPayment: 100000000,
      months: 12,
      firstDueDate: DateTime(2026, 11, 18),
      createdAt: DateTime(2026, 10, 18),
    );
    expect(SaleRequestDto.fromEntity(plan).toJson(), {
      'car_id': '3',
      'buyer_name': 'Sardor',
      'buyer_phone': '+998901234567',
      'type': 'plan',
      'sale_date': '2026-10-18',
      'price': 340000000,
      'down_payment': 100000000,
      'actual_down_payment': 100000000,
      'months': 12,
      'first_due_date': '2026-11-18',
    });

    final cash = Sale(
      carId: 4,
      buyerName: 'Jamshid',
      type: SaleType.cash,
      saleDate: DateTime(2026, 10, 18),
      price: 140000000,
      downPayment: 140000000,
      createdAt: DateTime(2026),
    );
    expect(SaleRequestDto.fromEntity(cash).toJson(), {
      'car_id': '4',
      'buyer_name': 'Jamshid',
      'type': 'cash',
      'sale_date': '2026-10-18',
      'price': 140000000,
    });
  });

  test('PaymentDto: tur va usul, bekor qilingan', () {
    final p = PaymentDto.fromJson({
      'id': 31,
      'sale_id': 7,
      'date': '2026-10-17',
      'amount': 7500000,
      'kind': 'DOWN',
      'method': 'card',
      'receipt_number': 'KVT-000031',
      'is_voided': true,
      'void_reason': 'Xato',
    }).toEntity();
    expect(p.kind, PaymentKind.down);
    expect(p.method, PaymentMethod.card);
    expect(p.isVoided, isTrue);
    expect(p.receiptNumber, 'KVT-000031');
    expect(
      PaymentRequestDto.fromEntity(
        Payment(saleId: 7, date: DateTime(2026, 10, 18), amount: 10000000, kind: PaymentKind.installment),
      ).toJson(),
      {'amount': 10000000, 'date': '2026-10-18', 'method': 'cash'},
    );
  });

  test('SettingsDto: hisobchi raqami', () {
    final s = SettingsDto.fromJson({
      'dealership_name': 'Avto Lux',
      'accountant_phone': '+998901234567',
      'reminder_enabled': true,
      'reminder_time': '09:00',
    }).toEntity();
    expect(s.accountantPhone, '+998901234567');
    expect(
      SettingsDto.fromEntity(const DealerSettings(accountantPhone: '+998 90 123 45 67')).toJson()['accountant_phone'],
      '+998901234567',
    );
  });
}

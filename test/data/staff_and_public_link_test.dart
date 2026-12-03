import 'package:avtohisob/app/home_navigation.dart';
import 'package:avtohisob/core/constants/app_info.dart';
import 'package:avtohisob/core/demo/demo_adapter.dart';
import 'package:avtohisob/core/network/api_client.dart';
import 'package:avtohisob/core/network/api_config.dart';
import 'package:avtohisob/core/network/api_exceptions.dart';
import 'package:avtohisob/core/network/auth_interceptor.dart';
import 'package:avtohisob/core/network/session_events.dart';
import 'package:avtohisob/features/auth/data/models/auth_dto.dart';
import 'package:avtohisob/features/auth/domain/entities/app_user.dart';
import 'package:avtohisob/features/sales/data/models/sale_dto.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/domain/logic/installment.dart';
import 'package:avtohisob/features/sales/domain/logic/sms_templates.dart';
import 'package:avtohisob/features/staff/domain/usecases/staff_usecases.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v2: xodimlar/rollar (F1), qarz eslatmasi (F2), mijozga ochiq havola (F3).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Rol va profil', () {
    test('login javobi: staff (va eski manager) — xodim, lavozim bilan', () {
      final staff = AuthUserDto.fromJson({
        'id': 7,
        'name': 'Sardor',
        'phone': '+998901112233',
        'role': 'staff',
        'position': 'Menejer',
        'dealership_id': 1,
        'dealership_name': 'Avto Lux',
      }).toEntity();
      expect(staff.role, UserRole.staff);
      expect(staff.isOwner, isFalse);
      expect(staff.position, 'Menejer');
      expect(staff.dealershipName, 'Avto Lux');
      expect(UserRole.parse('manager'), UserRole.staff);
      expect(UserRole.parse('owner'), UserRole.owner);
      expect(UserRole.parse(null), UserRole.owner);
    });

    test('xodim menyusida Hisobot va Foyda yo‘q', () {
      expect(tabsFor(owner: false).map((t) => t.$1), [HomeTab.cars, HomeTab.clients]);
      expect(tabsFor(owner: true).length, homeTabs.length);
    });

    test('STAFF_BLOCKED / salon bloklangan — sessiya sababi bilan yopiladi', () {
      Map<String, dynamic> body(String code, [String message = '']) => {
        'success': false,
        'message': message,
        'error': {'code': code},
      };
      expect(sessionDeniedReason(401, body('STAFF_BLOCKED')), contains('bloklangan'));
      expect(sessionDeniedReason(403, body('STAFF_BLOCKED', 'Bloklandingiz')), 'Bloklandingiz');
      expect(sessionDeniedReason(403, body('SUBSCRIPTION_EXPIRED')), contains('obunasi'));
      expect(sessionDeniedReason(403, body('FORBIDDEN_FOR_STAFF')), isNull);
      expect(sessionDeniedReason(401, body('TOKEN_EXPIRED')), isNull);
      expect(sessionDeniedReason(500, body('STAFF_BLOCKED')), isNull);
    });

    test('xodim formasi tekshiruvi', () {
      expect(validateStaffInput(name: 'A', phone: '+998901112233', pin: '1111'), 'Xodim ismini kiriting');
      expect(validateStaffInput(name: 'Sardor', phone: '+998 12', pin: '1111'), isNotNull);
      expect(validateStaffInput(name: 'Sardor', phone: '+998901112233', pin: '12a4'), contains('4 xonali'));
      expect(validateStaffInput(name: 'Sardor', phone: '+998 90 111 22 33', pin: '1111'), isNull);
      expect(validateStaffInput(name: 'Sardor'), isNull);
    });
  });

  group('Kim kiritgani va havola maydonlari', () {
    test('sotuv: created_by va public_link; eski yozuvda bo‘sh', () {
      final base = {
        'id': 1,
        'car_id': 2,
        'buyer_name': 'Alisher Karimov',
        'buyer_phone': '',
        'passport_photo': '',
        'type': 'plan',
        'sale_date': '2026-09-01',
        'price': 12000,
        'down_payment': 3000,
        'months': 3,
        'monthly_payment': 3000,
        'last_payment': 3000,
        'financed': 9000,
        'note': '',
        'status': 'active',
      };
      final sale = SaleDto.fromJson({
        ...base,
        'created_by': {'id': 'u1', 'name': 'Sardor'},
        'public_link': {'token': 'abc123', 'created_at': '2026-10-01'},
      }).toEntity();
      expect(sale.createdByName, 'Sardor');
      expect(sale.publicLinkToken, 'abc123');
      final old = SaleDto.fromJson({...base, 'created_by': null, 'public_link': null}).toEntity();
      expect(old.createdByName, isEmpty);
      expect(old.publicLinkToken, isEmpty);
    });

    test('to‘lov: created_by', () {
      final p = PaymentDto.fromJson({
        'id': 5,
        'sale_id': 1,
        'date': '2026-10-01',
        'amount': 3000,
        'kind': 'installment',
        'method': 'cash',
        'note': '',
        'receipt_number': 'KVT-1',
        'is_voided': false,
        'void_reason': '',
        'created_by': {'id': 'u1', 'name': 'Sardor'},
      }).toEntity();
      expect(p.createdByName, 'Sardor');
    });

    test('havola manzili: <WEB_URL>/q/<token>, sayt sozlanmagan — bo‘sh', () {
      expect(AppInfo.publicDebtUrl('tok', site: 'https://avtohisob.uz/'), 'https://avtohisob.uz/q/tok');
      expect(AppInfo.publicDebtUrl('tok', site: ''), isEmpty);
      expect(AppInfo.publicDebtUrl('', site: 'https://avtohisob.uz'), isEmpty);
    });
  });

  group('Eslatma matni (F2)', () {
    final sale = Sale(
      id: 1,
      carId: 2,
      buyerName: 'Alisher Karimov',
      type: SaleType.plan,
      saleDate: DateTime(2026, 9, 1),
      price: 12000,
      downPayment: 3000,
      months: 3,
      monthlyPayment: 3000,
      lastPayment: 3000,
      financed: 9000,
      createdAt: DateTime(2026, 9, 1),
    );
    final payments = [Payment(saleId: 1, date: DateTime(2026, 9, 1), amount: 3000, kind: PaymentKind.down)];

    test('kechikkan: salon, kun va summa, keyingi to‘lov, qoldiq, havola', () {
      final today = DateTime(2026, 10, 6);
      final s = summarizeSale(sale, payments, asOf: today);
      final text = SmsTemplates.debtReminder(
        sale: sale,
        summary: s,
        carModel: 'Cobalt',
        dealership: 'Avto Lux',
        link: 'https://x.uz/q/t',
        today: today,
      );
      expect(text, startsWith('Hurmatli Alisher!'));
      expect(text, contains('Avto Lux: “Cobalt”'));
      expect(text, contains('5 kun kechikdi: \$3 000'));
      expect(text, contains('Keyingi to‘lov: 01.11.2026 — \$3 000'));
      expect(text, contains('Umumiy qoldiq: \$9 000'));
      expect(text, contains('To‘lov jadvali: https://x.uz/q/t'));
    });

    test('kechikmagan, havolasiz', () {
      final today = DateTime(2026, 9, 20);
      final s = summarizeSale(sale, payments, asOf: today);
      final text = SmsTemplates.debtReminder(sale: sale, summary: s, carModel: 'Cobalt', today: today);
      expect(text, isNot(contains('kechikdi')));
      expect(text, contains('Keyingi to‘lov: 01.10.2026'));
      expect(text, isNot(contains('To‘lov jadvali')));
    });
  });

  group('Demo rejim: xodim va havola yo‘llari', () {
    late ApiClient client;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      client = ApiClient(
        config: ApiConfig(baseUrl: ''),
        session: SessionEvents(),
        dio: DemoAdapter.dio(const Duration(seconds: 5)),
      );
    });

    Future<Map<String, dynamic>> login(String phone, String pin) async =>
        ApiClient.extractMap(await client.post('/auth/login', body: {'phone': phone, 'password': pin}));

    // v3 (2026-12-02): xodim individual mashina tannarxi va foydasini ko'radi (umumiy hisobotlar — 403).
    test('xodim: rol staff, egasi yo‘llari 403, mashina tannarxi ko‘rinadi (v3)', () async {
      final me = await login('+998 90 111 22 33', '1111');
      expect(me['role'], 'staff');
      expect(me['position'], 'Menejer');
      await expectLater(
        client.get('/overheads'),
        throwsA(isA<ForbiddenException>().having((e) => e.message, 'message', forbiddenForStaffText)),
      );
      await expectLater(client.get('/staff'), throwsA(isA<ForbiddenException>()));
      final cars = ApiClient.extractList(await client.get('/cars'));
      expect(cars, isNotEmpty);
      await expectLater(client.get('/reports/cash'), throwsA(isA<ForbiddenException>()));
      expect(cars.first.containsKey('purchase_price'), isTrue);
      expect(cars.first.containsKey('cost_total'), isTrue);
      expect(cars.first['cost_total'], cars.first['total_expenses'], reason: 'total_expenses olingan narx bilan');
      final withPurchase = cars.firstWhere((c) => (c['purchase_price'] as int) > 0);
      final expenses = ApiClient.extractList(await client.get('/cars/${withPurchase['id']}/expenses'));
      expect(expenses.where((e) => e['title'] == 'Mashina olingan narxi'), isNotEmpty);
    });

    test('egasi: xodim qo‘shish cheklanmagan (12 ta), tahrirlash va o‘chirish', () async {
      await login('+998 99 000 00 00', '7777');
      Future<Map<String, dynamic>> add(int i) async => ApiClient.extractMap(
        await client.post('/staff', body: {'name': 'X$i', 'phone': '+99893000${(1000 + i)}', 'pin': '2222'}),
      );
      final added = [for (var i = 0; i < 12; i++) await add(i)];
      final list = ApiClient.extractList(await client.get('/staff'));
      expect(list.where((e) => e['is_active'] == true).length, greaterThanOrEqualTo(12));

      final edited = ApiClient.extractMap(await client.patch('/staff/${added.first['id']}', body: {'name': 'Yangi ism'}));
      expect(edited['name'], 'Yangi ism');

      await client.delete('/staff/${added.first['id']}');
      final after = ApiClient.extractList(await client.get('/staff'));
      expect(after.any((e) => e['id'] == added.first['id']), isFalse);
      await expectLater(client.delete('/staff/${added.first['id']}'), throwsA(isA<ApiException>()));
    });

    test('egasi: xodim qo‘shish, bloklash; bloklangan xodim kira olmaydi', () async {
      final me = await login('+998 99 000 00 00', '7777');
      expect(me['role'], 'owner');
      final added = ApiClient.extractMap(
        await client.post('/staff', body: {'name': 'Jasur', 'phone': '+998935554433', 'pin': '2222', 'position': 'Sotuvchi'}),
      );
      expect(added.containsKey('pin'), isFalse);
      await expectLater(
        client.post('/staff', body: {'name': 'Takror', 'phone': '+998935554433', 'pin': '2222'}),
        throwsA(isA<ConflictException>()),
      );
      await client.patch('/staff/${added['id']}', body: {'is_active': false});
      expect(ApiClient.extractList(await client.get('/staff')).length, 2);
      await expectLater(login('+998935554433', '2222'), throwsA(isA<ForbiddenException>()));
    });

    test('havola: yaratish (takror — o‘sha token), sotuvda ko‘rinadi, bekor qilish', () async {
      await login('+998 99 000 00 00', '7777');
      final sales = ApiClient.extractList(await client.get('/sales'));
      final id = sales.firstWhere((s) => s['status'] != 'cancelled')['id'];
      final first = ApiClient.extractMap(await client.post('/sales/$id/public-link'));
      final token = first['token'] as String;
      expect(token.length, greaterThanOrEqualTo(32));
      final again = ApiClient.extractMap(await client.post('/sales/$id/public-link'));
      expect(again['token'], token);
      expect((ApiClient.extractMap(await client.get('/sales/$id'))['public_link'] as Map)['token'], token);
      await client.delete('/sales/$id/public-link');
      expect(ApiClient.extractMap(await client.get('/sales/$id'))['public_link'], isNull);
    });
  });
}

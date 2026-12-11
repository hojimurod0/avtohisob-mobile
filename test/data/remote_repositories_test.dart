import 'package:avtohisob/core/error/app_failure.dart';
import 'package:avtohisob/core/network/api_exceptions.dart';
import 'package:avtohisob/core/events/data_changes.dart';
import 'package:avtohisob/features/sales/data/datasources/sales_remote_data_source.dart';
import 'package:avtohisob/features/sales/data/models/sale_dto.dart';
import 'package:avtohisob/features/sales/data/repositories/remote_sales_repository.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:flutter_test/flutter_test.dart';

SaleDto _sale(int id, {String status = 'active'}) => SaleDto.fromJson({
  'id': id,
  'car_id': id + 100,
  'buyer_name': 'Mijoz $id',
  'type': 'cash',
  'sale_date': '2026-10-0$id',
  'price': 100,
  'status': status,
});

PaymentDto _payment(int id, int saleId) =>
    PaymentDto.fromJson({'id': id, 'sale_id': saleId, 'date': '2026-10-10', 'amount': 100, 'kind': 'cash'});

class FakeSalesRemote implements SalesRemoteDataSource {
  SaleRequestDto? created;
  PaymentRequestDto? paid;
  String? voidReason;
  Object? throwOnCreate;

  /// Shartnoma to'lovlari (serverdagi holat).
  final serverPayments = <PaymentDto>[];

  /// To'lov serverda yoziladi, lekin javob kelmaydi (internet uzildi).
  bool loseResponse = false;

  /// To'lov serverga yetmaydi (yozilmaydi, javob ham yo'q).
  bool failPost = false;

  /// POST dan keyin to'lovlar ro'yxatini ham o'qib bo'lmaydi (internet butunlay uzildi).
  bool readsFailAfterPost = false;
  int posts = 0;
  final keys = <String?>[];

  @override
  Future<List<PaymentDto>> getPayments(int saleId) async {
    if (readsFailAfterPost && posts > 0) throw const NetworkException();
    return List.of(serverPayments);
  }

  @override
  Future<List<SaleDto>> getSales() async => [_sale(1), _sale(2, status: 'cancelled'), _sale(3, status: 'closed')];

  @override
  Future<List<PaymentDto>> getAllPayments({required String from, required String to}) async => [
    _payment(1, 1),
    _payment(2, 2),
    _payment(3, 3),
  ];

  @override
  Future<SaleDto> createSale(SaleRequestDto request) async {
    if (throwOnCreate != null) throw throwOnCreate!;
    created = request;
    return _sale(9);
  }

  @override
  Future<String?> addPayment(int saleId, PaymentRequestDto request, {String? idempotencyKey, String? deviceToken}) async {
    posts++;
    keys.add(idempotencyKey);
    if (failPost) throw const NetworkException();
    paid = request;
    serverPayments.add(
      PaymentDto.fromJson({
        'id': 100 + posts,
        'sale_id': saleId,
        'date': request.date,
        'amount': request.amount,
        'kind': 'installment',
        'receipt_number': 'KVT-0001$posts',
      }),
    );
    if (loseResponse) throw const NetworkException();
    return 'KVT-000042';
  }

  @override
  Future<void> voidPayment(int paymentId, {required String reason}) async => voidReason = reason;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeSalesRemote remote;
  late RemoteSalesRepository repo;
  late int notified;

  setUp(() {
    remote = FakeSalesRemote();
    final changes = DataChanges();
    notified = 0;
    changes.stream.listen((_) => notified++);
    repo = RemoteSalesRepository(remote: remote, changes: changes);
  });

  // M-1: bekor qilingan shartnoma ham keladi (`cancel` bilan) — SalesBloc uni alohida saqlaydi.
  test('bekor qilingan shartnoma belgilanib keladi, faollar ro‘yxati undan tashqari', () async {
    final sales = await repo.getSales();
    expect(sales.map((s) => s.id), [3, 2, 1]); // yangi sana tepada
    expect(sales.where((s) => !s.isCancelled).map((s) => s.id), [3, 1]);
    expect(sales.singleWhere((s) => s.id == 2).isCancelled, isTrue);
  });

  test('sotuv: birinchi to‘lov alohida yuborilmaydi (server o‘zi yozadi)', () async {
    final sale = Sale(
      carId: 5,
      buyerName: 'Ali',
      type: SaleType.cash,
      saleDate: DateTime(2026, 10, 18),
      price: 100,
      downPayment: 100,
      createdAt: DateTime(2026),
    );
    final id = await repo.createSale(sale, Payment(saleId: 0, date: DateTime(2026, 10, 18), amount: 100, kind: PaymentKind.cash));
    await Future<void>.delayed(Duration.zero);
    expect(id, 9);
    expect(remote.created!.carId, 5);
    expect(remote.paid, isNull);
    expect(notified, 1);
  });

  test('to‘lov server kvitansiya raqamini qaytaradi', () async {
    final receipt = await repo.addPayment(Payment(saleId: 1, date: DateTime(2026, 10, 18), amount: 50, kind: PaymentKind.installment));
    expect(receipt, 'KVT-000042');
    expect(remote.paid!.toJson(), {'amount': 50, 'date': '2026-10-18', 'method': 'cash'});
  });

  test('to‘lovni o‘chirish serverda "bekor qilish" bo‘ladi', () async {
    await repo.deletePayment(31);
    expect(remote.voidReason, isNotEmpty);
  });

  test('server xatosi AppFailure ga aylanadi (ekran xabarni ko‘rsatadi)', () async {
    remote.throwOnCreate = const ConflictException('Bu mashina allaqachon sotilgan');
    final sale = Sale(
      carId: 5,
      buyerName: 'Ali',
      type: SaleType.cash,
      saleDate: DateTime(2026, 10, 18),
      price: 100,
      downPayment: 100,
      createdAt: DateTime(2026),
    );
    await expectLater(
      repo.createSale(sale, null),
      throwsA(isA<AppFailure>().having((e) => e.message, 'message', 'Bu mashina allaqachon sotilgan')),
    );
  });

  test('409 (webda sotilgan) — ro‘yxatlar serverdan qayta yuklanadi', () async {
    remote.throwOnCreate = const ConflictException('Bu mashina allaqachon sotilgan');
    final sale = Sale(
      carId: 5,
      buyerName: 'Ali',
      type: SaleType.cash,
      saleDate: DateTime(2026, 10, 18),
      price: 100,
      downPayment: 100,
      createdAt: DateTime(2026),
    );
    await expectLater(repo.createSale(sale, null), throwsA(isA<AppFailure>()));
    await Future<void>.delayed(Duration.zero);
    expect(notified, 1);
  });

  group('to‘lov ikki marta yozilmaydi', () {
    Payment pay() => Payment(saleId: 1, date: DateTime(2026, 10, 18), amount: 50, kind: PaymentKind.installment);

    test('javob kelmadi, lekin server yozgan — muvaffaqiyat, qayta yuborilmaydi', () async {
      remote.loseResponse = true;
      final receipt = await repo.addPayment(pay());
      expect(receipt, 'KVT-00011');
      expect(remote.posts, 1);
      expect(remote.keys.single, isNotEmpty);
    });

    test('tekshirib bo‘lmadi — xato; qayta bosilganda avval tekshiriladi, ikkinchi to‘lov yaratilmaydi', () async {
      // Server yozdi, javob kelmadi va tekshirishga ham internet yo'q.
      remote
        ..loseResponse = true
        ..readsFailAfterPost = true;
      await expectLater(repo.addPayment(pay()), throwsA(isA<AppFailure>()));
      remote.readsFailAfterPost = false;
      final receipt = await repo.addPayment(pay());
      expect(receipt, 'KVT-00011');
      expect(remote.posts, 1);
      expect(remote.serverPayments.length, 1);
    });

    test('server yozmagan bo‘lsa — o‘sha kalit bilan qayta yuboriladi', () async {
      remote
        ..failPost = true
        ..readsFailAfterPost = true;
      await expectLater(repo.addPayment(pay()), throwsA(isA<AppFailure>()));
      remote
        ..failPost = false
        ..readsFailAfterPost = false;
      await repo.addPayment(pay());
      expect(remote.posts, 2);
      expect(remote.keys[0], remote.keys[1]);
      expect(remote.serverPayments.length, 1);
    });
  });

  test('sotuv: javob kelmadi, lekin server yozgan — qayta urinishda 409 emas, muvaffaqiyat', () async {
    remote.throwOnCreate = const NetworkException();
    final sale = Sale(
      carId: 101,
      buyerName: 'Mijoz 1',
      type: SaleType.cash,
      saleDate: DateTime(2026, 10, 1),
      price: 100,
      downPayment: 100,
      createdAt: DateTime(2026),
    );
    expect(await repo.createSale(sale, null), 1);
  });
}

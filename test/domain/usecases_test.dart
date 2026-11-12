import 'package:avtohisob/core/error/app_failure.dart';
import 'package:avtohisob/core/utils/dates.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtohisob/features/sales/domain/usecases/sales_usecases.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeStore store;
  late FakePhotos photos;

  setUp(() {
    store = FakeStore();
    photos = FakePhotos();
  });

  Matcher failsWith(String text) => throwsA(isA<AppFailure>().having((e) => e.message, 'message', contains(text)));

  SaleDraft plan(int carId, {int down = 20000000, int months = 12, DateTime? date}) => SaleDraft(
    carId: carId,
    buyerName: 'Azizbek',
    type: SaleType.plan,
    saleDate: date ?? today(),
    price: 100000000,
    downPayment: down,
    months: months,
  );

  group('SaveCar', () {
    test('rejects a second in-stock car with the same plate', () async {
      final save = SaveCar(store);
      await save(testCar(plate: '01 A 123 BC'));
      expect(() => save(testCar(plate: '01a123bc')), failsWith('davlat raqamli'));
    });
  });

  group('SellCar', () {
    test('marks the car sold and records the down payment', () async {
      final carId = await store.addCar(testCar());
      final saleId = await SellCar(store, store)(plan(carId));
      expect((await store.getCar(carId))!.inStock, isFalse);
      final payments = await store.getPaymentsOf(saleId);
      expect(payments.single.kind, PaymentKind.down);
      expect(payments.single.amount, 20000000);
    });

    test('cannot sell the same car twice', () async {
      final carId = await store.addCar(testCar());
      final sell = SellCar(store, store);
      await sell(plan(carId));
      expect(() => sell(plan(carId)), failsWith('allaqachon sotilgan'));
    });

    test('validates down payment and months', () async {
      final carId = await store.addCar(testCar());
      final sell = SellCar(store, store);
      expect(() => sell(plan(carId, down: 100000000)), failsWith('Boshlang‘ich'));
      expect(() => sell(plan(carId, months: 0)), failsWith('Muddat'));
      expect(() => sell(plan(carId, date: today().add(const Duration(days: 1)))), failsWith('kelajakda'));
    });
  });

  group('AddPayment', () {
    late int saleId;

    setUp(() async {
      final carId = await store.addCar(testCar());
      saleId = await SellCar(store, store)(plan(carId, date: addMonths(today(), -2)));
    });

    test('rejects more than the remaining debt', () {
      expect(() => AddPayment(store)(saleId: saleId, amount: 90000000, date: today()), failsWith('qarzdan ko‘p'));
    });

    test('rejects future dates and dates before the sale', () {
      final add = AddPayment(store);
      expect(() => add(saleId: saleId, amount: 1000, date: today().add(const Duration(days: 1))), failsWith('kelajakda'));
      expect(() => add(saleId: saleId, amount: 1000, date: addMonths(today(), -3)), failsWith('oldin'));
    });

    test('stores a valid installment', () async {
      await AddPayment(store)(saleId: saleId, amount: 5000000, date: today(), method: PaymentMethod.card);
      final installments = (await store.getPaymentsOf(saleId)).where((p) => p.kind == PaymentKind.installment);
      expect(installments.single.method, PaymentMethod.card);
    });
  });

  test('CancelSale returns the car to stock and deletes the passport photo', () async {
    final carId = await store.addCar(testCar());
    final saleId = await SellCar(store, store)(
      SaleDraft(carId: carId, buyerName: 'Test', passportPhoto: 'passport.jpg', type: SaleType.cash, saleDate: today(), price: 100000000),
    );
    await CancelSale(store, photos)(saleId);
    expect((await store.getCar(carId))!.inStock, isTrue);
    expect(store.payments, isEmpty);
    expect(photos.deleted, ['passport.jpg']);
  });

  test('DeletePayment refuses to delete the down payment', () async {
    final carId = await store.addCar(testCar());
    final saleId = await SellCar(store, store)(plan(carId));
    final down = (await store.getPaymentsOf(saleId)).single;
    expect(() => DeletePayment(store)(down), failsWith('Boshlang‘ich'));
  });
}

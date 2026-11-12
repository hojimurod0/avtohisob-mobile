import '../support/demo_seeder.dart';
import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/domain/logic/installment.dart';
import 'package:avtohisob/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtohisob/features/sales/domain/usecases/sales_usecases.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeStore store;

  Future<void> seed() =>
      DemoSeeder(inventory: store, sales: store, saveCar: SaveCar(store), sellCar: SellCar(store, store), addPayment: AddPayment(store))();

  SaleSummary summaryOf(String buyer) {
    final sale = store.sales.firstWhere((s) => s.buyerName.startsWith(buyer));
    return summarizeSale(sale, store.payments.where((p) => p.saleId == sale.id).toList());
  }

  String modelOf(Sale s) => store.cars.firstWhere((c) => c.id == s.carId).model;

  setUp(() => store = FakeStore());

  test('namuna: 6 ta mashina, 1 naqd, 3 nasiya (1 qarzdor), 2 omborda', () async {
    await seed();

    expect(store.cars.map((c) => c.model).toSet(), {'Onix', 'Cobalt', 'Gentra', 'Lacetti', 'Damas', 'Labo'});
    expect(store.cars.where((c) => c.inStock).map((c) => c.model), ['Damas', 'Labo']);
    expect(store.sales.where((s) => !s.isPlan).map(modelOf).toSet(), {'Lacetti'});
    expect(store.sales.where((s) => s.isPlan).map(modelOf).toSet(), {'Onix', 'Cobalt', 'Gentra'});
  });

  test('namuna: 2 ta nasiya o‘z vaqtida, 1 tasi kechikkan', () async {
    await seed();

    final jasur = summaryOf('Jasur');
    expect(jasur.isOverdue, isFalse);
    expect(jasur.paidMonths, 2);
    expect(summaryOf('Abror').isOverdue, isFalse);

    final shohruh = summaryOf('Shohruh');
    expect(shohruh.overdueDays, 10);
    expect(shohruh.overdueAmount, 500); // 1-oy 1 000 $ dan 500 $ to'lagan

    expect(summaryOf('Sardor').isClosed, isTrue);
  });

  test('qayta chaqirilsa dublikat yaratmaydi', () async {
    await seed();
    final cars = store.cars.length, sales = store.sales.length, payments = store.payments.length;
    await seed();
    expect(store.cars.length, cars);
    expect(store.sales.length, sales);
    expect(store.payments.length, payments);
  });

  test('shu raqamli haqiqiy mashinaga tegmaydi', () async {
    await store.addCar(Car(model: 'Tracker', plate: '01 O 111 OA', price: 1, createdAt: DateTime(2026)));
    await seed();
    final tracker = store.cars.singleWhere((c) => c.model == 'Tracker');
    expect(tracker.inStock, isTrue);
    expect(store.cars.where((c) => c.model == 'Onix'), isEmpty);
  });
}

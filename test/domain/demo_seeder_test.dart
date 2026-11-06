import '../support/demo_seeder.dart';
import 'package:avtosavdo/features/cars/domain/entities/car.dart';
import 'package:avtosavdo/features/sales/domain/entities/sale.dart';
import 'package:avtosavdo/features/sales/domain/logic/installment.dart';
import 'package:avtosavdo/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtosavdo/features/sales/domain/usecases/sales_usecases.dart';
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

  test('namuna: 7 ta mashina "Chevrolet"siz, 2 naqd, 4 nasiya, 1 omborda', () async {
    await seed();

    expect(store.cars.map((c) => c.model).toSet(), {'Onix', 'Cobalt', 'Nexia', 'Malibu', 'Gentra', 'Spark', 'Monza'});
    expect(store.cars.where((c) => c.inStock).map((c) => c.model), ['Spark']);
    expect(store.sales.where((s) => !s.isPlan).map(modelOf).toSet(), {'Malibu', 'Monza'});
    expect(store.sales.where((s) => s.isPlan).map(modelOf).toSet(), {'Onix', 'Cobalt', 'Nexia', 'Gentra'});
  });

  test('namuna: 2 ta nasiya o‘z vaqtida, 2 tasi kechikkan', () async {
    await seed();

    final jasur = summaryOf('Jasur');
    expect(jasur.isOverdue, isFalse);
    expect(jasur.paidMonths, 2);
    expect(summaryOf('Abror').isOverdue, isFalse);

    expect(summaryOf('Dilshod').overdueDays, 45);
    final shohruh = summaryOf('Shohruh');
    expect(shohruh.overdueDays, 10);
    expect(shohruh.overdueAmount, 241); // 1-oy 691 $ dan 450 $ to'lagan

    expect(summaryOf('Sardor').isClosed, isTrue);
    expect(summaryOf('Kamol').isClosed, isTrue);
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

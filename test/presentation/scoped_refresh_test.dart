import 'package:avtohisob/core/error/app_failure.dart';
import 'package:avtohisob/core/events/data_changes.dart';
import 'package:avtohisob/core/utils/dates.dart';
import 'package:avtohisob/features/cars/presentation/bloc/inventory_bloc.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/presentation/bloc/sales_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

/// M-1: yozuvdan keyin butun portfel emas, faqat ta'sirlangan obyekt qayta o'qiladi.
void main() {
  late FakeStore store;

  Sale sale(int id, int carId) => Sale(
    id: id,
    carId: carId,
    buyerName: 'Xaridor $id',
    type: SaleType.cash,
    saleDate: today(),
    price: 1000,
    downPayment: 1000,
    createdAt: today(),
  );

  setUp(() {
    store = FakeStore()
      ..cars.addAll([testCar(id: 1), testCar(id: 2, model: 'Nexia')])
      ..sales.addAll([sale(10, 1), sale(11, 2)]);
  });

  test('to‘lovdan keyin faqat shu shartnoma qayta o‘qiladi', () async {
    final bloc = SalesBloc(store)..add(const SalesStarted());
    await pumpEventQueue();
    expect(store.fullSalesLoads, 1);

    store.payments.add(Payment(id: 5, saleId: 10, date: today(), amount: 300, kind: PaymentKind.cash));
    store.notifyScoped(DataChange.sale(10));
    await pumpEventQueue();

    expect(store.fullSalesLoads, 1);
    expect(store.saleReloads, 1);
    expect(bloc.state.paymentsOf(10).map((p) => p.id), [5]);
    expect(bloc.state.sales.map((s) => s.id), unorderedEquals([10, 11]));
    await bloc.close();
  });

  test('bekor qilingan (serverda yo‘q) shartnoma ro‘yxatdan chiqadi; faqat mashina o‘zgarsa sotuvlar so‘ralmaydi', () async {
    final bloc = SalesBloc(store)..add(const SalesStarted());
    await pumpEventQueue();

    store.sales.removeWhere((s) => s.id == 11);
    store
      ..notifyScoped(DataChange.sale(11))
      ..notifyScoped(DataChange.car(1));
    await pumpEventQueue();

    expect(bloc.state.sales.map((s) => s.id), [10]);
    expect(bloc.state.summaries.keys, [10]);
    expect(store.fullSalesLoads, 1);
    await bloc.close();
  });

  test('ombor: faqat ta‘sirlangan mashina yangilanadi, o‘chirilgani chiqadi', () async {
    final bloc = InventoryBloc(store)..add(const InventoryStarted());
    await pumpEventQueue();
    expect(store.fullCarLoads, 1);

    store.cars[0] = testCar(id: 1, price: 5);
    store.cars.removeAt(1);
    store.notifyScoped(const DataChange(cars: {1, 2}));
    await pumpEventQueue();

    expect(store.fullCarLoads, 1);
    expect(store.carReloads, 2);
    expect(bloc.state.cars.map((c) => (c.id, c.price)), [(1, 5)]);
    await bloc.close();
  });

  test('to‘liq signal (boshqa qurilmada o‘zgargan) — hammasi qayta yuklanadi', () async {
    final bloc = InventoryBloc(store)..add(const InventoryStarted());
    await pumpEventQueue();
    store.notifyScoped(const DataChange.all());
    await pumpEventQueue();
    expect(store.fullCarLoads, 2);
    expect(store.carReloads, 0);
    await bloc.close();
  });

  test('DataChange.merge va retryDelay', () {
    expect(DataChange.sale(1).merge(DataChange.car(2)).sales, {1});
    expect(DataChange.sale(1).merge(const DataChange.all()).all, isTrue);
    expect(DataChange.none.isEmpty, isTrue);
    expect(retryDelay(const AppFailure('x', retryAfter: 1)), const Duration(seconds: 5));
    expect(retryDelay(const AppFailure('x', retryAfter: 3600)), const Duration(minutes: 2));
    expect(retryDelay(const AppFailure('x')), isNull);
  });
}

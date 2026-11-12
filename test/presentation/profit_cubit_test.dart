import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/costs/domain/usecases/costs_usecases.dart';
import 'package:avtohisob/features/costs/presentation/bloc/profit_cubit.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

Sale _sale(int carId, {bool legacy = false}) => Sale(
  carId: carId,
  buyerName: 'X',
  type: SaleType.cash,
  saleDate: DateTime(2026, 10, 1),
  price: 100,
  downPayment: 100,
  isLegacy: legacy,
  createdAt: DateTime(2026, 10, 1),
);

void main() {
  test('foyda uchun mashinalar: sotilganlar, avvalgilarsiz; ro‘yxatda yo‘q mashina ham so‘raladi', () {
    final cars = [
      Car(id: 1, model: 'Cobalt', price: 0, status: CarStatus.sold, createdAt: DateTime(2026)),
      Car(id: 2, model: 'Spark', price: 0, createdAt: DateTime(2026)),
    ];
    final result = ProfitCubit.relevantCars(cars, [_sale(1), _sale(3), _sale(4, legacy: true)]);
    expect(result.map((c) => c.id), [1, 3]);
    expect(result.last.totalExpenses, isNull, reason: 'noma’lum — xarajatlari serverdan so‘raladi');
  });

  test('yuklash davomida "yangilash" bosilsa — keyin majburiy qayta yuklanadi', () async {
    final costs = FakeCosts();
    final cubit = ProfitCubit(loadExpenses: LoadCarsExpenses(costs));
    final car = Car(id: 1, model: 'Cobalt', price: 0, status: CarStatus.sold, totalExpenses: 100, createdAt: DateTime(2026));
    final first = cubit.sync([car], [_sale(1)]);
    final refresh = cubit.refresh();
    await Future.wait([first, refresh]);
    expect(costs.requested, [1, 1], reason: 'birinchi yuklash va navbatdagi majburiy yangilash');
    expect(cubit.state.ready, isTrue);
    await cubit.close();
  });
}

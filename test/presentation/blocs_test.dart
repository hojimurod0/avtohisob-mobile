import 'package:avtosavdo/core/utils/dates.dart';
import 'package:avtosavdo/features/sales/domain/entities/sale.dart';
import 'package:avtosavdo/features/sales/domain/usecases/sales_usecases.dart';
import 'package:avtosavdo/features/sales/presentation/bloc/sell_cubit.dart';
import 'package:avtosavdo/core/bloc/action_cubit.dart';
import 'package:avtosavdo/features/cars/presentation/bloc/inventory_bloc.dart';
import 'package:avtosavdo/features/sales/presentation/bloc/sales_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeStore store;
  late FakePhotos photos;

  setUp(() {
    store = FakeStore();
    photos = FakePhotos();
  });

  group('SellCubit', () {
    blocTest<SellCubit, SellState>(
      'stays on step 1 and reports an error when no car is selected',
      build: () => SellCubit(sellCar: SellCar(store, store), photos: photos),
      act: (cubit) => cubit.next(),
      expect: () => [
        isA<SellState>()
            .having((s) => s.step, 'step', SellStep.car)
            .having((s) => s.action.status, 'status', ActionStatus.failure)
            .having((s) => s.action.message, 'message', 'Mashinani tanlang'),
      ],
    );

    blocTest<SellCubit, SellState>(
      'starts on step 2 when opened from a car page and requires the buyer name',
      build: () => SellCubit(sellCar: SellCar(store, store), photos: photos, carId: 1, carPrice: 1000),
      act: (cubit) => cubit.next(),
      verify: (cubit) {
        expect(cubit.state.step, SellStep.buyer);
        expect(cubit.state.action.message, 'Xaridor ismini kiriting');
      },
    );

    test('SellCubit rejects incomplete phone numbers', () async {
      final cubit = SellCubit(sellCar: SellCar(store, store), photos: photos, carId: 1, carPrice: 1000)
        ..buyerNameChanged('Ali')
        ..buyerPhoneChanged('+998 94 123');
      await cubit.next();
      expect(cubit.state.step, SellStep.buyer);
      expect(cubit.state.action.message, contains('Telefon raqamini to‘liq kiriting'));
      await cubit.close();
    });

    test('SellCubit requires the buyer phone number', () async {
      final cubit = SellCubit(sellCar: SellCar(store, store), photos: photos, carId: 1, carPrice: 1000)..buyerNameChanged('Ali');
      await cubit.next();
      expect(cubit.state.step, SellStep.buyer);
      expect(cubit.state.action.message, 'Mijozning telefon raqamini kiriting');
      await cubit.close();
    });

    test('completes a cash sale and returns the new sale id', () async {
      final carId = await store.addCar(testCar());
      final cubit = SellCubit(sellCar: SellCar(store, store), photos: photos, carId: carId, carPrice: 100000000)
        ..buyerNameChanged('Azizbek')
        ..buyerPhoneChanged('+998 90 123 45 67')
        ..typeChanged(SaleType.cash);
      await cubit.next(); // xaridor -> to'lov
      await cubit.next(); // to'lov -> tekshirish
      expect(cubit.state.step, SellStep.review);
      await cubit.next(); // tasdiqlash
      expect(cubit.state.action.status, ActionStatus.success);
      expect(store.sales.single.id, cubit.state.action.result);
      await cubit.close();
      expect(photos.deleted, isEmpty);
    });

    test('plan sale stores the chosen first due date and splits the rest without interest', () async {
      final carId = await store.addCar(testCar());
      final firstDue = today().add(const Duration(days: 10));
      final cubit = SellCubit(sellCar: SellCar(store, store), photos: photos, carId: carId, carPrice: 100000000)
        ..buyerNameChanged('Azizbek')
        ..buyerPhoneChanged('+998 90 123 45 67')
        ..typeChanged(SaleType.plan)
        ..downPaymentChanged(40000000)
        ..monthsChanged(6)
        ..firstDueChanged(firstDue);
      expect(cubit.state.plan.monthly, 10000000);
      expect(cubit.state.schedule.first.dueDate, firstDue);
      expect(cubit.state.schedule.last.balanceAfter, 0);
      await cubit.next();
      await cubit.next();
      await cubit.next();
      final sale = store.sales.single;
      expect(sale.firstDueDate, firstDue);
      expect(sale.contractTotal, 100000000);
      await cubit.close();
    });

    test('terms step blocks a down payment that is not less than the price', () async {
      final cubit = SellCubit(sellCar: SellCar(store, store), photos: photos, carId: 1, carPrice: 1000000)
        ..buyerNameChanged('Xurshid')
        ..buyerPhoneChanged('+998 90 123 45 67')
        ..typeChanged(SaleType.plan)
        ..downPaymentChanged(1000000);
      await cubit.next();
      await cubit.next();
      expect(cubit.state.step, SellStep.terms);
      expect(cubit.state.termsError, contains('Boshlang‘ich'));
      await cubit.close();
    });
  });

  blocTest<InventoryBloc, InventoryState>(
    'InventoryBloc loads cars',
    setUp: () => store.cars.add(testCar(id: 1)),
    build: () => InventoryBloc(store),
    act: (bloc) => bloc.add(const InventoryStarted()),
    expect: () => [isA<InventoryState>().having((s) => s.status, 'status', LoadStatus.ready).having((s) => s.stockCars.length, 'stock', 1)],
  );

  test('SalesBloc computes overdue sales', () async {
    final carId = await store.addCar(testCar());
    await SellCar(store, store)(
      SaleDraft(carId: carId, buyerName: 'Kechikkan', type: SaleType.plan, saleDate: addMonths(today(), -3), price: 100000000, months: 12),
    );
    final bloc = SalesBloc(store)..add(const SalesStarted());
    await expectLater(bloc.stream, emits(isA<SalesState>().having((s) => s.overdue.length, 'overdue', 1)));
    expect(bloc.state.summaryOf(bloc.state.sales.single).overdueDays, greaterThan(0));
    await bloc.close();
  });
}

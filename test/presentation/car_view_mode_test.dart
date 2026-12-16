import 'package:avtohisob/core/di/injection.dart';
import 'package:avtohisob/core/network/api_config.dart';
import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtohisob/features/cars/presentation/bloc/inventory_bloc.dart';
import 'package:avtohisob/features/cars/presentation/screens/cars_screen.dart';
import 'package:avtohisob/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtohisob/features/sales/presentation/bloc/sales_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

/// Mashinalar sahifasi: faqat ro'yxat ko'rinishi (grid va almashtirish tugmasi yo'q), Hero (asosiy rasm).
void main() {
  late FakeStore store;

  setUp(() async {
    store = FakeStore()
      ..cars.addAll([
        testCar(id: 1, model: 'Cobalt').copyWith(coverPhotoId: 'photo-1'),
        testCar(id: 2, model: 'Nexia').copyWith(coverPhotoId: 'photo-2'),
      ]);
    await sl.reset();
    sl
      ..registerSingleton(ApiConfig(baseUrl: 'http://test/api/v1'))
      ..registerSingleton<InventoryRepository>(store)
      ..registerSingleton<SalesRepository>(store);
    registerFakeCarPhotos(sl);
  });

  Widget wrap() => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => InventoryBloc(sl())..add(const InventoryStarted())),
      BlocProvider(create: (_) => SalesBloc(sl())..add(const SalesStarted())),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: const CarsScreen()),
  );

  testWidgets('faqat ro‘yxat ko‘rinishi — har bir kartada Hero, almashtirish tugmasi yo‘q', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.byType(CarCard), findsNWidgets(2));
    expect(find.byType(Hero), findsNWidgets(2));
    expect(find.byIcon(Icons.grid_view_rounded), findsNothing);
    expect(find.byIcon(Icons.view_agenda_rounded), findsNothing);
  });

  testWidgets('tor telefonda (320 px) sarlavha va davlat raqami to‘liq, overflow yo‘q', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store.cars
      ..clear()
      ..add(testCar(id: 1, model: 'Chevrolet Cobalt', plate: '01A123BC').copyWith(year: 2023));

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Mashinalar'), findsOneWidget);
    expect(find.byType(PlateBadge), findsOneWidget);
    final card = tester.getRect(find.byType(CarCard));
    final plate = tester.getRect(find.byType(PlateBadge));
    expect(plate.right, lessThanOrEqualTo(card.right));
  });

  group('ko‘p mashina (150+ diler) — kartalar bo‘lib-bo‘lib quriladi', () {
    setUp(() {
      store.cars
        ..clear()
        ..addAll([for (var i = 1; i <= 100; i++) testCar(id: i, model: 'Car $i')]);
    });

    // Ro'yxat oxiridagi "yana yuklanmoqda" belgisi doim aylanadi — pumpAndSettle o'rniga aniq vaqt.
    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('ro‘yxat: 100 tadan faqat birinchi bo‘lak (≤30) quriladi', (tester) async {
      await tester.pumpWidget(wrap());
      await settle(tester);

      final built = find.byType(CarCard, skipOffstage: false).evaluate().length;
      expect(built, greaterThan(0));
      expect(built, lessThanOrEqualTo(30));
    });

    testWidgets('pastga aylantirilganda oxirgi mashinagacha yetib boradi', (tester) async {
      await tester.pumpWidget(wrap());
      await settle(tester);

      final scrollable = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.text('Car 100'), 500, scrollable: scrollable, maxScrolls: 200);
      expect(find.text('Car 100'), findsOneWidget);
    });
  });
}

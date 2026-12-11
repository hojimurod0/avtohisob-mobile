import 'package:avtohisob/core/di/injection.dart';
import 'package:avtohisob/core/network/api_config.dart';
import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtohisob/features/cars/presentation/bloc/inventory_bloc.dart';
import 'package:avtohisob/features/cars/presentation/screens/cars_screen.dart';
import 'package:avtohisob/features/cars/presentation/widgets/car_photo_image.dart';
import 'package:avtohisob/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtohisob/features/sales/presentation/bloc/sales_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

/// Mashinalar sahifasidagi ro'yxat ↔ katakcha (grid) almashtirish tugmasi: Hero (asosiy rasm) va
/// implicit (tanlangan tomon fon ichimligi) animatsiyalar bilan birga.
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

  testWidgets('boshlanishda ro‘yxat ko‘rinishi — har bir kartada Hero (asosiy rasmdan)', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.byType(CarCard), findsNWidgets(2));
    expect(find.byType(CarGridCard), findsNothing);
    expect(find.byType(Hero), findsNWidgets(2));
  });

  testWidgets('katakcha tugmasi bosilsa — grid ko‘rinishiga siljib o‘tadi, xato chiqmaydi', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    // Almashtirish paytida eski (ro'yxat) kartalar darhol olib tashlanadi, yangilari ketma-ket chiqadi —
    // bir xil Hero tegi ikki marta turib qolsa ("multiple heroes share the same tag") shu yerda xato chiqadi.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    expect(find.byType(CarGridCard), findsNWidgets(2));
    expect(find.byType(CarCard), findsNothing);
    expect(find.byType(Hero), findsNWidgets(2));
  });

  testWidgets('grid dan ro‘yxatga qaytganda ham xatosiz almashadi', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(CarGridCard), findsNWidgets(2));

    await tester.tap(find.byIcon(Icons.view_agenda_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    expect(find.byType(CarCard), findsNWidgets(2));
    expect(find.byType(CarGridCard), findsNothing);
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

    testWidgets('katakcha: 100 tadan faqat birinchi bo‘lak (≤30) quriladi', (tester) async {
      await tester.pumpWidget(wrap());
      await settle(tester);
      await tester.tap(find.byIcon(Icons.grid_view_rounded));
      await settle(tester);

      expect(find.byType(CarCard, skipOffstage: false), findsNothing);
      final built = find.byType(CarGridCard, skipOffstage: false).evaluate().length;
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

  testWidgets('planshetda katakchadagi rasm katakcha enini to‘liq egallaydi (200 px da qolmaydi)', (tester) async {
    tester.view
      ..physicalSize = const Size(1024, 1366)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store.cars.add(testCar(id: 3, model: 'Malibu'));

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();

    expect(find.byType(CarGridCard), findsNWidgets(3));
    for (var i = 0; i < 3; i++) {
      final card = tester.getRect(find.byType(CarGridCard).at(i));
      final photo = tester.getRect(find.descendant(of: find.byType(CarGridCard).at(i), matching: find.byType(CarThumbnail)));
      expect(card.width, greaterThan(220), reason: 'planshetda katakcha keng bo‘ladi');
      // Kartaning ichki chekkasi 10 px — rasm chapdan o'nggacha cho'ziladi.
      expect(photo.width, moreOrLessEquals(card.width - 20, epsilon: 0.5));
      expect(photo.left, moreOrLessEquals(card.left + 10, epsilon: 0.5));
    }
  });
}

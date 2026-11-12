import 'dart:convert';

import 'package:avtohisob/app/app_providers.dart';
import 'package:avtohisob/core/di/injection.dart';
import 'package:avtohisob/core/network/api_config.dart';
import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/core/utils/dates.dart';
import 'package:avtohisob/core/widgets/kit.dart';
import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtohisob/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtohisob/features/cars/presentation/bloc/inventory_bloc.dart';
import 'package:avtohisob/features/cars/presentation/screens/car_detail_screen.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/domain/repositories/passport_image_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/photo_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtohisob/features/sales/domain/usecases/sales_usecases.dart';
import 'package:avtohisob/features/sales/presentation/bloc/sales_bloc.dart';
import 'package:avtohisob/features/sales/presentation/screens/contract_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

/// Haqiqiy shriftlar: o'lchamlar telefondagidek chiqsin (test shrifti har harfni kvadrat qiladi).
Future<void> _loadFonts() async {
  final manifest = json.decode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    final fonts = (entry['fonts'] as List).cast<Map<String, dynamic>>();
    for (final name in {family, if (family == 'Onest') 'Roboto'}) {
      final loader = FontLoader(name);
      for (final f in fonts) {
        loader.addFont(rootBundle.load(f['asset'] as String));
      }
      await loader.load();
    }
  }
}

/// Pasport bloklari: mashina sahifasi (eski egasi), shartnoma (yangi va eski egasi), avvalgi mashina formasi.
void main() {
  late FakeStore store;
  late FakePhotos photos;

  setUpAll(_loadFonts);

  setUp(() async {
    store = FakeStore();
    photos = FakePhotos();
    await sl.reset();
    sl
      ..registerSingleton(ApiConfig(baseUrl: 'http://test/api/v1'))
      ..registerSingleton<InventoryRepository>(store)
      ..registerSingleton<SalesRepository>(store)
      ..registerSingleton<PhotoRepository>(photos)
      ..registerSingleton<PassportImageRepository>(FakePassportImages())
      ..registerFactory(() => DeleteCar(sl()))
      ..registerFactory(() => UpdateSellerPassportIds(sl()))
      ..registerFactory(() => AttachSellerPassportPhoto(sl(), sl()))
      ..registerFactory(() => DeletePayment(sl()))
      ..registerFactory(() => VoidPayment(sl()))
      ..registerFactory(() => CancelSale(sl(), sl()))
      ..registerFactory(() => AttachPassportPhoto(sl(), sl()))
      ..registerFactory(() => UpdatePassportIds(sl()));
    registerFakeCosts(sl);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester, Widget screen, {double width = 1170}) async {
    tester.view.physicalSize = Size(width, 4000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        sl: sl,
        child: MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => InventoryBloc(sl())..add(const InventoryStarted())),
            BlocProvider(create: (_) => SalesBloc(sl())..add(const SalesStarted())),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: screen),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(tester);
  }

  Finder field(String label) =>
      find.descendant(of: find.byWidgetPredicate((w) => w is LabeledField && w.label == label), matching: find.byType(TextField));

  testWidgets('mashina sahifasi: pasport bloki ma’lumot bo‘lmasa ham bor, raqam tahrirlanadi, rasm yuklanadi', (tester) async {
    final id = await store.addCar(Car(model: 'Cobalt', year: 2024, price: 1000, createdAt: DateTime(2026)));
    await open(tester, CarDetailScreen(carId: id));

    expect(find.text('Kimdan olindi — pasport'), findsOneWidget);
    expect(find.text('Pasport: Kiritilmagan'), findsOneWidget);
    expect(find.text('Old tomoni'), findsOneWidget);
    expect(find.text('Orqa tomoni'), findsOneWidget);

    // Raqamlarni tahrirlash.
    await tester.tap(find.text('Pasport: Kiritilmagan'));
    await settle(tester);
    await tester.enterText(field('ID-karta raqami'), 'AD1234567');
    await tester.enterText(field('JShShIR'), '50208037340059');
    await tester.tap(find.text('Saqlash'));
    await settle(tester);
    expect(store.cars.single.sellerPassportNumber, 'AD1234567');
    expect(store.cars.single.sellerPassportPinfl, '50208037340059');
    expect(find.text('Pasport: AD 1234567'), findsOneWidget);

    // Orqa tomoni rasmini yuklash (kamera).
    photos.next = '/photos/back.jpg';
    await tester.tap(find.text('Orqa tomoni'));
    await settle(tester);
    await tester.tap(find.text('Kamera'));
    await settle(tester);
    expect(store.cars.single.sellerPassportPhotoBack, '/photos/back.jpg');
  });

  testWidgets('shartnoma: yangi egasi va eski egasi pasporti birga ko‘rinadi', (tester) async {
    final carId = await store.addCar(
      Car(
        model: 'Cobalt',
        year: 2024,
        price: 1000,
        sellerName: 'Anvar',
        sellerPhone: '+998 90 111 22 33',
        sellerPassportNumber: 'AA1112233',
        sellerPassportPinfl: '31234567890124',
        createdAt: DateTime(2026),
      ),
    );
    final saleId = await store.createSale(
      Sale(
        carId: carId,
        buyerName: 'Azizbek',
        buyerPhone: '+998 90 123 45 67',
        passportNumber: 'AD1234567',
        passportPinfl: '50208037340059',
        type: SaleType.cash,
        saleDate: today(),
        price: 1000,
        downPayment: 1000,
        createdAt: today(),
      ),
      null,
    );
    await open(tester, ContractScreen(saleId: saleId));

    expect(find.text('Pasport — yangi egasi'), findsOneWidget);
    expect(find.text('ID-karta: AD 1234567'), findsOneWidget);
    expect(find.text('Eski egasi — kimdan olingan'), findsOneWidget);
    expect(find.text('Pasport: AA 1112233'), findsOneWidget);
    expect(find.text('JShShIR: 31234567890124'), findsOneWidget);
  });
}

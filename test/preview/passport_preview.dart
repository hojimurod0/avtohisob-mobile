// Pasport oqimlarini brauzerda qo'lda tekshirish: soxta xotira bazasi, namuna mashina va sotuvlar.
//   flutter build web -t test/preview/passport_preview.dart
import 'package:avtohisob/app/app_providers.dart';
import 'package:avtohisob/core/di/injection.dart';
import 'package:avtohisob/core/network/api_config.dart';
import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/core/utils/dates.dart';
import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtohisob/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtohisob/features/cars/presentation/bloc/inventory_bloc.dart';
import 'package:avtohisob/features/cars/presentation/screens/car_detail_screen.dart';
import 'package:avtohisob/features/cars/presentation/screens/car_form_screen.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/domain/repositories/passport_image_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/photo_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtohisob/features/sales/domain/usecases/sales_usecases.dart';
import 'package:avtohisob/features/sales/presentation/bloc/sales_bloc.dart';
import 'package:avtohisob/features/sales/presentation/screens/contract_screen.dart';
import 'package:avtohisob/features/sales/presentation/screens/sell_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../helpers/fakes.dart';

late FakeStore store;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  store = FakeStore();
  sl
    ..registerSingleton<ApiConfig>(ApiConfig(baseUrl: 'http://localhost/api/v1'))
    ..registerSingleton<InventoryRepository>(store)
    ..registerSingleton<SalesRepository>(store)
    ..registerSingleton<PhotoRepository>(FakePhotos())
    ..registerSingleton<PassportImageRepository>(FakePassportImages())
    ..registerFactory(() => SaveCar(sl()))
    ..registerFactory(() => DeleteCar(sl()))
    ..registerFactory(() => UpdateSellerPassportIds(sl()))
    ..registerFactory(() => AttachSellerPassportPhoto(sl(), sl()))
    ..registerFactory(() => SellCar(sl(), sl()))
    ..registerFactory(() => AddPayment(sl()))
    ..registerFactory(() => DeletePayment(sl()))
    ..registerFactory(() => VoidPayment(sl()))
    ..registerFactory(() => CancelSale(sl(), sl()))
    ..registerFactory(() => AttachPassportPhoto(sl(), sl()))
    ..registerFactory(() => UpdatePassportIds(sl()))
    ..registerFactory(() => PassportPhotosPending(sl()));
  registerFakeCarPhotos(sl);

  // Pasportsiz mashina va to'liq pasportli, sotilgan mashina.
  await store.addCar(Car(model: 'Nexia 3', year: 2019, plate: '01 A 123 AB', price: 7000, createdAt: today()));
  final soldCar = await store.addCar(
    Car(
      model: 'Cobalt',
      year: 2022,
      plate: '10 B 777 CC',
      price: 12000,
      sellerName: 'Anvar Karimov',
      sellerPhone: '+998 90 111 22 33',
      sellerPassportNumber: 'AA1112233',
      sellerPassportPinfl: '31234567890124',
      createdAt: today().subtract(const Duration(days: 20)),
    ),
  );
  await store.createSale(
    Sale(
      carId: soldCar,
      buyerName: 'Azizbek Rustamov',
      buyerPhone: '+998 90 123 45 67',
      passportNumber: 'AD1234567',
      passportPinfl: '50208037340059',
      type: SaleType.plan,
      saleDate: today().subtract(const Duration(days: 10)),
      price: 12000,
      downPayment: 4000,
      months: 4,
      firstDueDate: addMonths(today().subtract(const Duration(days: 10)), 1),
      monthlyPayment: 2000,
      lastPayment: 2000,
      financed: 8000,
      createdAt: today(),
    ),
    null,
  );

  runApp(
    AppScope(
      sl: sl,
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => InventoryBloc(sl())..add(const InventoryStarted())),
          BlocProvider(create: (_) => SalesBloc(sl())..add(const SalesStarted())),
        ],
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.light(), home: const _Menu()),
      ),
    ),
  );
}

class _Menu extends StatelessWidget {
  const _Menu();

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryBloc>().state;
    final sales = context.watch<SalesBloc>().state.sales;
    void go(Widget w) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(title: const Text('Pasport sinovi')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton(onPressed: () => go(const CarFormScreen()), child: const Text('1. Mashina olish')),
          const SizedBox(height: 8),
          for (final car in inventory.cars) ...[
            OutlinedButton(
              onPressed: () => go(CarDetailScreen(carId: car.id!)),
              child: Text('Mashina: ${car.model}'),
            ),
            const SizedBox(height: 8),
          ],
          FilledButton(onPressed: () => startSale(context), child: const Text('2. Sotish')),
          const SizedBox(height: 8),
          for (final s in sales) ...[
            OutlinedButton(
              onPressed: () => go(ContractScreen(saleId: s.id!)),
              child: Text('Mijoz: ${s.buyerName}'),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

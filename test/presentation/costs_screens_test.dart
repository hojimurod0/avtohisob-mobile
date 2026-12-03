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
import 'package:avtohisob/features/cars/presentation/screens/car_form_screen.dart';
import 'package:avtohisob/features/costs/domain/entities/car_expense.dart';
import 'package:avtohisob/features/costs/domain/logic/costs.dart';
import 'package:avtohisob/features/costs/presentation/screens/profit_cars_screen.dart';
import 'package:avtohisob/features/costs/presentation/screens/profit_screen.dart';
import 'package:avtohisob/features/notifications/domain/entities/app_notification.dart';
import 'package:avtohisob/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:avtohisob/features/notifications/domain/usecases/notification_usecases.dart';
import 'package:avtohisob/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/sales/domain/repositories/passport_image_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/photo_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtohisob/features/sales/domain/usecases/sales_usecases.dart';
import 'package:avtohisob/features/sales/presentation/bloc/sales_bloc.dart';
import 'package:avtohisob/features/sales/presentation/screens/sell_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

class _NoNotifications implements NotificationsRepository {
  @override
  Future<NotificationsPage> getNotifications({int page = 1}) async => (items: const <AppNotification>[], hasMore: false, unreadCount: null);

  @override
  Future<Set<String>> markManyRead(List<String> ids) async => const {};

  @override
  Future<void> markRead(String id) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeStore store;
  late FakeCosts costs;

  setUp(() async {
    store = FakeStore();
    await sl.reset();
    sl
      ..registerSingleton(ApiConfig(baseUrl: 'http://test/api/v1'))
      ..registerSingleton<InventoryRepository>(store)
      ..registerSingleton<SalesRepository>(store)
      ..registerSingleton<PhotoRepository>(FakePhotos())
      ..registerSingleton<PassportImageRepository>(FakePassportImages())
      ..registerFactory(() => SaveCar(sl()))
      ..registerFactory(() => DeleteCar(sl()))
      ..registerFactory(() => UpdateSellerPassportIds(sl()))
      ..registerFactory(() => AttachSellerPassportPhoto(sl(), sl()))
      ..registerFactory(() => SellCar(sl(), sl()))
      ..registerFactory(() => PassportPhotosPending(sl()));
    costs = registerFakeCosts(sl);
    registerFakeCarPhotos(sl);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester, Widget screen, {double width = 1170}) async {
    tester.view.physicalSize = Size(width, 9000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final notifications = _NoNotifications();
    await tester.pumpWidget(
      AppScope(
        sl: sl,
        child: MultiBlocProvider(
          providers: [
            BlocProvider(lazy: false, create: (_) => InventoryBloc(sl())..add(const InventoryStarted())),
            BlocProvider(lazy: false, create: (_) => SalesBloc(sl())..add(const SalesStarted())),
            BlocProvider(
              create: (_) => NotificationsCubit(
                getNotifications: GetNotifications(notifications),
                markRead: MarkNotificationRead(notifications),
                markManyRead: MarkNotificationsRead(notifications),
              ),
            ),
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

  CarExpense exp(int carId, String title, int amount) =>
      CarExpense(id: '$carId-$title', carId: carId, date: today(), title: title, amount: amount);

  /// Omborga mashina qo'shib, bugun [price] ga sotadi.
  Future<int> soldCar(WidgetTester tester, {required int price}) async {
    final id = await store.addCar(Car(model: 'Cobalt', year: 2024, price: price, createdAt: DateTime(2026)));
    await store.createSale(
      Sale(carId: id, buyerName: 'Azizbek', type: SaleType.cash, saleDate: today(), price: price, downPayment: price, createdAt: today()),
      null,
    );
    return id;
  }

  testWidgets('Foyda sahifasi: jami, bosilsa sotilgan mashinalar ro‘yxati', (tester) async {
    final id = await soldCar(tester, price: 9500);
    costs.expenses[id] = [exp(id, purchaseExpenseTitle, 8000), exp(id, 'Ta’mir', 300)];
    await open(tester, const Scaffold(body: ProfitScreen()));

    expect(find.text('Foyda'), findsWidgets);
    // Tartib: 1. Olingan narxi, 2. Xarajatlar, 3. Sotilgan narxi, 4. Foyda.
    // 'Foyda' sarlavhada ham bor — kartadagisi (oxirgisi) olinadi.
    final order = [
      find.text('Olingan narxi').first,
      find.text('Xarajatlar').first,
      find.text('Sotilgan narxi').first,
      find.text('Foyda').last,
    ].map((f) => tester.getTopLeft(f).dy).toList();
    expect(order, [...order]..sort(), reason: 'yuqoridan pastga shu tartibda');
    expect(find.text(r'$1 200'), findsOneWidget);
    expect(find.text('Xarajat qo‘shish'), findsNothing, reason: 'xarajat faqat mashina sahifasida qo‘shiladi');
    expect(find.textContaining('%'), findsNothing, reason: 'foizlar ko‘rsatilmaydi');

    // Bosilganda — sotilgan mashinalar: olingan, xarajat, sotilgan, foyda.
    await tester.tap(find.text('Sotilgan mashinalar · 1 ta'));
    await settle(tester);
    expect(find.byType(ProfitCarsScreen), findsOneWidget);
    expect(find.text('Cobalt'), findsOneWidget);
    for (final (label, value) in [
      ('Olingan narxi', r'$8 000'),
      ('Xarajat', r'$300'),
      ('Sotilgan narxi', r'$9 500'),
      ('Foyda', r'$1 200'),
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
      expect(find.text(value), findsWidgets, reason: value);
    }
    expect(find.text('Jami'), findsOneWidget);

    // Mashinani bossangiz — mashina sahifasi.
    await tester.tap(find.text('Cobalt'));
    await settle(tester);
    expect(find.text('Tannarx va foyda'), findsOneWidget);
  });

  testWidgets('Foyda sahifasi: "Hammasi" va zarar qizil yozuvda', (tester) async {
    final id = await soldCar(tester, price: 7000);
    costs.expenses[id] = [exp(id, purchaseExpenseTitle, 7200)];
    await open(tester, const Scaffold(body: ProfitScreen()));
    expect(find.text('Zarar'), findsWidgets, reason: 'kartada (diagramma izohida ham bor)');
    expect(find.text(r'-$200'), findsOneWidget);
    await tester.tap(find.text('Hammasi'));
    await settle(tester);
    expect(find.textContaining('Butun davr'), findsOneWidget);
    expect(find.text(r'-$200'), findsOneWidget);
  });

  testWidgets('Foyda sahifasi: olingan narxi yo‘q mashina alohida ko‘rsatiladi', (tester) async {
    await soldCar(tester, price: 9500);
    await open(tester, const Scaffold(body: ProfitScreen()));
    expect(find.textContaining('olingan narxi yo‘q — hisobga kirmadi'), findsOneWidget);
    expect(find.text('Qanday hisoblanadi?'), findsOneWidget);
    await tester.tap(find.text('Sotilgan mashinalar · 1 ta'));
    await settle(tester);
    expect(find.text('Olingan narxi kiritilmagan — bosib kiriting'), findsOneWidget);
  });

  testWidgets('Mashina sahifasi: tannarx, xarajat qo‘shish va olingan narxini o‘zgartirish', (tester) async {
    final id = await store.addCar(Car(model: 'Cobalt', year: 2024, price: 9500, createdAt: DateTime(2026)));
    costs.expenses[id] = [exp(id, purchaseExpenseTitle, 8000), exp(id, 'Ta’mir', 300)];
    await open(tester, CarDetailScreen(carId: id));

    expect(find.text('Tannarx va foyda'), findsOneWidget);
    expect(find.text('Qilingan xarajatlar'), findsOneWidget);
    expect(find.text('Sotish narxi'), findsOneWidget);
    expect(find.text('Kutilgan foyda'), findsOneWidget);
    expect(find.text(r'$1 200'), findsOneWidget);

    await tester.tap(find.text('Xarajat qo‘shish'));
    await settle(tester);
    await tester.tap(find.text('Yuvish'));
    await tester.enterText(field('Summa'), '50');
    await tester.tap(find.text('Qo‘shish'));
    await settle(tester);
    expect(costs.expenses[id]!.map((e) => e.title), contains('Yuvish'));
    expect(find.text(r'$1 150'), findsOneWidget);

    await tester.tap(find.byTooltip('Olingan narxini o‘zgartirish'));
    await settle(tester);
    await tester.enterText(field('Mashina necha pulga olindi'), '9600');
    await tester.tap(find.text('Saqlash'));
    await settle(tester);
    expect(costs.expenses[id]!.where((e) => e.isPurchase).map((e) => e.amount), [9600]);
    expect(find.text('Zarar'), findsOneWidget);
    expect(find.text(r'-$450'), findsOneWidget);
  });

  testWidgets('Sotish: tannarx ma’lum bo‘lsa "shu narxda foyda" (foizsiz)', (tester) async {
    final id = await store.addCar(Car(model: 'Cobalt', year: 2024, price: 9500, createdAt: DateTime(2026)));
    costs.expenses[id] = [exp(id, purchaseExpenseTitle, 8000), exp(id, 'Ta’mir', 300)];
    // Forma ombor yuklangach ochiladi (ilovadagidek: mashina sahifasidan "Sotish").
    await open(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(body: SellForm(carId: id, standalone: true)),
              ),
            ),
            child: const Text('sotish'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('sotish'));
    await settle(tester);

    expect(find.text(r'Shu narxda foyda +$1 200'), findsOneWidget);
    await tester.enterText(field('Narxi'), '8000');
    await settle(tester);
    expect(find.text(r'Shu narxda zarar −$300'), findsOneWidget);
  });

  testWidgets('Mashina formasi: olingan narxi xarajat sifatida saqlanadi', (tester) async {
    await open(tester, const CarFormScreen());
    await tester.tap(find.text('Raqamsiz'));
    await tester.enterText(field('Mashina nomi'), 'Cobalt');
    await tester.enterText(field('Yili'), '2024');
    await tester.enterText(field('Olingan narxi'), '7000');
    await tester.enterText(field('Uning telefon raqami'), '901234567');
    await tester.pump();
    await tester.tap(find.text('Omborga qo‘shish'));
    await settle(tester);

    final car = store.cars.single;
    expect(costs.expenses[car.id]!.single.title, purchaseExpenseTitle);
    expect(costs.expenses[car.id]!.single.amount, 7000);
  });

  testWidgets('Mashina formasi (tahrir): olingan narxi o‘qiladi, o‘zgarmasa qayta yozilmaydi', (tester) async {
    final id = await store.addCar(
      Car(model: 'Cobalt', year: 2024, price: 9500, sellerPhone: '+998 90 123 45 67', createdAt: DateTime(2026)),
    );
    costs.expenses[id] = [exp(id, purchaseExpenseTitle, 8000)];
    await open(tester, CarFormScreen(car: store.cars.single));
    expect(find.text('8 000'), findsOneWidget);

    await tester.tap(find.text('Saqlash'));
    await settle(tester);
    expect(costs.expenses[id]!.single.id, '$id-$purchaseExpenseTitle', reason: 'o‘zgarmagan narx qayta yozilmaydi');
  });
}

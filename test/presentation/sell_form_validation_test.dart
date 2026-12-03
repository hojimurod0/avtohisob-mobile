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
import 'package:avtohisob/features/costs/domain/entities/car_expense.dart';
import 'package:avtohisob/features/costs/domain/entities/overhead.dart';
import 'package:avtohisob/features/costs/domain/repositories/costs_repositories.dart';
import 'package:avtohisob/features/costs/presentation/screens/profit_screen.dart';
import 'package:avtohisob/features/notifications/domain/entities/app_notification.dart';
import 'package:avtohisob/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:avtohisob/features/notifications/domain/usecases/notification_usecases.dart';
import 'package:avtohisob/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:avtohisob/features/costs/domain/logic/costs.dart';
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

/// Sotish formasidagi B1/B2 (dizayn tahlili): boshlang'ich to'lov narxdan oshganda va noto'g'ri sana yozilganda
/// forma jim turmasligi — foydalanuvchi sababini darhol ko'rishi kerak.
void main() {
  group('Sotuv sanasi: yozilgan matnni tekshirish', () {
    test('mavjud sana o‘qiladi, 31-fevral yo‘q', () {
      expect(parseTypedDate('15.03.2026'), DateTime(2026, 3, 15));
      expect(parseTypedDate('31.02.2026'), isNull);
      expect(parseTypedDate('00.01.2026'), isNull);
      expect(parseTypedDate('12.13.2026'), isNull);
      expect(parseTypedDate('1.3.2026'), isNull);
    });

    test('xato matni: yozish tugamaguncha jim, keyin sababini aytadi', () {
      expect(dateTileError(''), isNull);
      expect(dateTileError('31.02'), isNull);
      expect(dateTileError('31.02.2026'), 'Bunday sana yo‘q');
      expect(dateTileError('aa.bb.cccc'), 'kk.oo.yyyy ko‘rinishida yozing');
      final tomorrow = today().add(const Duration(days: 1));
      final t = '${tomorrow.day.toString().padLeft(2, '0')}.${tomorrow.month.toString().padLeft(2, '0')}.${tomorrow.year}';
      expect(dateTileError(t), 'Kelgusi sana bo‘lmaydi');
      expect(dateTileError('01.01.2010'), 'Sana juda eski');
      expect(dateTileError('15.03.2025'), isNull);
    });
  });

  group('Ekranda', () {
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

    Future<void> open(WidgetTester tester, Widget screen) async {
      tester.view.physicalSize = const Size(1170, 9000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          sl: sl,
          child: MultiBlocProvider(
            providers: [
              BlocProvider(lazy: false, create: (_) => InventoryBloc(sl())..add(const InventoryStarted())),
              BlocProvider(lazy: false, create: (_) => SalesBloc(sl())..add(const SalesStarted())),
              BlocProvider(
                create: (_) => NotificationsCubit(
                  getNotifications: GetNotifications(_NoNotifications()),
                  markRead: MarkNotificationRead(_NoNotifications()),
                  markManyRead: MarkNotificationsRead(_NoNotifications()),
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

    Future<void> openSellForm(WidgetTester tester, int carId) async {
      // Forma ombor yuklangach ochiladi (ilovadagidek: mashina sahifasidan "Sotish").
      await open(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => Scaffold(body: SellForm(carId: carId, standalone: true))),
              ),
              child: const Text('sotish'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('sotish'));
      await settle(tester);
    }

    Finder field(String label) =>
        find.descendant(of: find.byWidgetPredicate((w) => w is LabeledField && w.label == label), matching: find.byType(TextField));

    testWidgets('B1: boshlang‘ich to‘lov narxdan katta — xato darhol, "Qoldiq" ko‘rinmaydi', (tester) async {
      final id = await store.addCar(Car(model: 'Cobalt', year: 2024, price: 7500, createdAt: DateTime(2026)));
      await openSellForm(tester, id);

      await tester.tap(find.text('Nasiya'));
      await settle(tester);
      await tester.enterText(field('Narxi'), '7500');
      await tester.enterText(field('Muddat (oy)'), '6');
      await tester.enterText(field('Boshlang‘ich to‘lov'), '2000');
      await settle(tester);
      expect(find.textContaining('Qoldiq'), findsOneWidget);
      expect(find.text('Narxdan kam bo‘lishi kerak'), findsNothing);

      await tester.enterText(field('Boshlang‘ich to‘lov'), '9000');
      await settle(tester);
      // "Davom etish" bosilmasdan ham sabab ko'rinadi, noto'g'ri "Qoldiq $0" chiqmaydi.
      expect(find.text('Narxdan kam bo‘lishi kerak'), findsOneWidget);
      expect(find.textContaining('Qoldiq'), findsNothing);
    });

    testWidgets('B2: noto‘g‘ri sotuv sanasi jimgina qaytmaydi — "Bunday sana yo‘q"', (tester) async {
      final id = await store.addCar(Car(model: 'Cobalt', year: 2024, price: 7500, createdAt: DateTime(2026)));
      await openSellForm(tester, id);

      final dateField = find.descendant(of: find.byType(DateTile), matching: find.byType(TextField));
      await tester.enterText(dateField, '31.02.2026');
      await settle(tester);
      expect(find.text('Bunday sana yo‘q'), findsOneWidget);

      await tester.enterText(dateField, '15.03.2025');
      await settle(tester);
      expect(find.text('Bunday sana yo‘q'), findsNothing);
      expect(tester.widget<DateTile>(find.byType(DateTile)).date, DateTime(2025, 3, 15));
    });

    testWidgets('B6: mashina sahifasida foyda "umumiy xarajatlarsiz" deb izohlanadi', (tester) async {
      final id = await store.addCar(Car(model: 'Damas', year: 2023, price: 6500, createdAt: DateTime(2026)));
      costs.expenses[id] = [CarExpense(id: '$id-p', carId: id, date: today(), title: purchaseExpenseTitle, amount: 5500)];
      await store.createSale(
        Sale(carId: id, buyerName: 'Azizbek', type: SaleType.cash, saleDate: today(), price: 6500, downPayment: 6500, createdAt: today()),
        null,
      );
      await open(tester, CarDetailScreen(carId: id));

      expect(find.text('Foyda'), findsOneWidget);
      expect(find.text('umumiy xarajatlarsiz'), findsOneWidget);
    });

    testWidgets('Foyda sahifasi: 2-karta umumiy xarajatni ham qo‘shadi, 4-karta sof foyda (veb bilan bir xil)', (tester) async {
      final id = await store.addCar(Car(model: 'Cobalt', year: 2024, price: 7500, createdAt: DateTime(2026)));
      costs.expenses[id] = [
        CarExpense(id: '$id-p', carId: id, date: today(), title: purchaseExpenseTitle, amount: 6000),
        CarExpense(id: '$id-t', carId: id, date: today(), title: 'Ta‘mir', amount: 580),
      ];
      await store.createSale(
        Sale(carId: id, buyerName: 'Azizbek', type: SaleType.cash, saleDate: today(), price: 7500, downPayment: 7500, createdAt: today()),
        null,
      );
      (sl<OverheadRepository>() as dynamic).items.add(Overhead(id: 'o1', date: today(), category: 'Ijara', amount: 400));
      await open(tester, const Scaffold(body: ProfitScreen()));

      expect(find.text('Xarajatlar'), findsOneWidget);
      expect(find.text(r'$980'), findsOneWidget);
      expect(find.text('mashinaga \$580\numumiy \$400'), findsOneWidget);
      // 4-karta va pastdagi "Sof foyda" bir xil son.
      expect(find.text(r'$520'), findsNWidgets(2));
    });
  });
}

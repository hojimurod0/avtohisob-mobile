import 'package:avtohisob/app/app_providers.dart';
import 'package:avtohisob/features/auth/domain/entities/app_user.dart';
import 'package:avtohisob/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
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
import 'package:avtohisob/features/notifications/domain/entities/app_notification.dart';
import 'package:avtohisob/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:avtohisob/features/notifications/domain/usecases/notification_usecases.dart';
import 'package:avtohisob/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:avtohisob/features/sales/domain/repositories/passport_image_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/photo_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtohisob/features/sales/domain/usecases/sales_usecases.dart';
import 'package:avtohisob/features/sales/presentation/bloc/sales_bloc.dart';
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


/// Xodim (yoki egasi) sifatida kirilgan sessiya.
class _Auth extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

AuthBloc _auth(UserRole role) {
  final bloc = _Auth();
  whenListen(
    bloc,
    const Stream<AuthState>.empty(),
    initialState: AuthState(
      status: AuthStatus.authenticated,
      user: AppUser(id: 1, name: role == UserRole.staff ? 'Sardor' : 'Egasi', phone: '+998901112233', role: role),
    ),
  );
  return bloc;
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

  Future<void> open(WidgetTester tester, Widget screen, {UserRole role = UserRole.staff}) async {
    tester.view.physicalSize = const Size(1170, 9000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final notifications = _NoNotifications();
    await tester.pumpWidget(
      AppScope(
        sl: sl,
        child: MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: _auth(role)),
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

  CarExpense exp(int carId, String title, int amount) =>
      CarExpense(id: '$carId-$title', carId: carId, date: today(), title: title, amount: amount);

  testWidgets('Xodim: mashina kartasida tannarx va kutilgan foyda ko‘rinadi, o‘chirish va narxni almashtirish yo‘q', (tester) async {
    final id = await store.addCar(Car(model: 'Cobalt', year: 2024, price: 12000, createdByName: 'Sardor', createdAt: DateTime(2026)));
    costs.expenses[id] = [exp(id, purchaseExpenseTitle, 10000), exp(id, 'Ta’mir', 300), exp(id, 'Hujjat', 100), exp(id, 'Yuvish', 50)];
    await open(tester, CarDetailScreen(carId: id));

    expect(find.text('Tannarx va foyda'), findsOneWidget);
    expect(find.text('Kutilgan foyda'), findsOneWidget);
    expect(find.text(r'$1 550'), findsOneWidget);
    expect(find.byTooltip('O‘chirish'), findsNothing, reason: 'xarajatni o‘chirish — faqat egasi');
    expect(find.byTooltip('Olingan narxini o‘zgartirish'), findsNothing, reason: 'kiritilgan narxni almashtirish — faqat egasi');
    expect(find.text('Xarajat qo‘shish'), findsOneWidget);
    // Kim olgan.
    expect(find.text('Kim olgan va kim sotgan'), findsOneWidget);
    expect(find.text('Sardor'), findsOneWidget);
    expect(find.text('Ombordan o‘chirish'), findsNothing);
  });

  testWidgets('Xodim: olingan narxi kiritilmagan bo‘lsa — kiritadi', (tester) async {
    final id = await store.addCar(Car(model: 'Cobalt', year: 2024, price: 12000, createdAt: DateTime(2026)));
    costs.expenses[id] = [exp(id, 'Ta’mir', 300)];
    await open(tester, CarDetailScreen(carId: id));

    expect(find.text('Kiritilmagan'), findsOneWidget);
    await tester.tap(find.byTooltip('Olingan narxini kiritish'));
    await settle(tester);
    await tester.enterText(
      find.descendant(of: find.byWidgetPredicate((w) => w is LabeledField && w.label == 'Mashina necha pulga olindi'), matching: find.byType(TextField)),
      '10000',
    );
    await tester.tap(find.text('Saqlash'));
    await settle(tester);
    expect(costs.expenses[id]!.where((e) => e.isPurchase).map((e) => e.amount), [10000]);
    expect(find.text(r'$1 700'), findsOneWidget);
  });

  testWidgets('Egasi: o‘chirish va olingan narxini o‘zgartirish bor; eski yozuvda "—"', (tester) async {
    final id = await store.addCar(Car(model: 'Cobalt', year: 2024, price: 12000, createdAt: DateTime(2026)));
    costs.expenses[id] = [exp(id, purchaseExpenseTitle, 10000), exp(id, 'Ta’mir', 300)];
    await open(tester, CarDetailScreen(carId: id), role: UserRole.owner);

    expect(find.byTooltip('O‘chirish'), findsOneWidget);
    expect(find.byTooltip('Olingan narxini o‘zgartirish'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('Xodim: tahrirda kiritilgan olingan narxi faqat ko‘rinadi', (tester) async {
    final id = await store.addCar(
      Car(model: 'Cobalt', year: 2024, price: 9500, sellerPhone: '+998 90 123 45 67', createdAt: DateTime(2026)),
    );
    costs.expenses[id] = [exp(id, purchaseExpenseTitle, 8000)];
    await open(tester, CarFormScreen(car: store.cars.single));

    expect(find.text(r'Olingan narxi: $8 000'), findsOneWidget);
    expect(find.text('O‘zgartirish — faqat salon egasi'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is LabeledField && w.label == 'Olingan narxi'), findsNothing);
  });

  testWidgets('Xodim: tahrirda olingan narxi yo‘q bo‘lsa — maydon bor', (tester) async {
    await store.addCar(Car(model: 'Cobalt', year: 2024, price: 9500, sellerPhone: '+998 90 123 45 67', createdAt: DateTime(2026)));
    await open(tester, CarFormScreen(car: store.cars.single));
    expect(find.byWidgetPredicate((w) => w is LabeledField && w.label == 'Olingan narxi'), findsOneWidget);
  });
}

import 'package:avtosavdo/app/home_shell.dart';
import 'package:avtosavdo/core/di/injection.dart';
import 'package:avtosavdo/core/network/api_config.dart';
import 'package:avtosavdo/core/theme/app_theme.dart';
import 'package:avtosavdo/core/widgets/kit.dart';
import 'package:avtosavdo/features/auth/domain/repositories/auth_repository.dart';
import 'package:avtosavdo/features/auth/domain/usecases/login.dart';
import 'package:avtosavdo/features/auth/domain/usecases/logout.dart';
import 'package:avtosavdo/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:avtosavdo/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtosavdo/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtosavdo/features/cars/presentation/bloc/inventory_bloc.dart';
import 'package:avtosavdo/features/notifications/domain/entities/app_notification.dart';
import 'package:avtosavdo/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:avtosavdo/features/notifications/domain/usecases/notification_usecases.dart';
import 'package:avtosavdo/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:avtosavdo/features/reminders/domain/logic/reminders.dart';
import 'package:avtosavdo/features/reminders/domain/repositories/reminder_repository.dart';
import 'package:avtosavdo/features/reminders/presentation/bloc/reminder_cubit.dart';
import 'package:avtosavdo/features/sales/domain/repositories/passport_image_repository.dart';
import 'package:avtosavdo/features/sales/domain/repositories/photo_repository.dart';
import 'package:avtosavdo/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtosavdo/features/sales/domain/usecases/sales_usecases.dart';
import 'package:avtosavdo/features/sales/presentation/bloc/sales_bloc.dart';
import '../support/demo_seeder.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fakes.dart';

class _NoNotifications implements NotificationsRepository {
  @override
  Future<NotificationsPage> getNotifications({int page = 1}) async => (items: const <AppNotification>[], hasMore: false);

  @override
  Future<Set<String>> markManyRead(List<String> ids) async => const {};

  @override
  Future<void> markRead(String id) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Profil bo'limi uchun: kirish holati kerak emas.
class _NoAuth implements AuthRepository {
  @override
  Stream<void> get sessionExpired => const Stream.empty();

  @override
  bool get hasSession => false;

  @override
  dynamic noSuchMethod(Invocation invocation) async => null;
}

class _NoReminders implements ReminderScheduler, ReminderSettingsRepository {
  ReminderSettings _settings = const ReminderSettings();

  @override
  Future<ReminderSettings> load() async => _settings;

  @override
  Future<void> save(ReminderSettings settings) async => _settings = settings;

  @override
  dynamic noSuchMethod(Invocation invocation) async => null;
}

/// Haqiqiy shriftlar (Onest + ikonlar): o'lchamlar telefondagidek chiqsin (test shrifti har harfni kvadrat qiladi).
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

void main() {
  late FakeStore store;
  late FakeCosts costs;

  setUpAll(_loadFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    HomeShell.tab.value = HomeTab.cars;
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
      ..registerFactory(() => SellCar(sl(), sl()))
      ..registerFactory(() => AddPayment(sl()))
      ..registerFactory(() => DeletePayment(sl()))
      ..registerFactory(() => VoidPayment(sl()))
      ..registerFactory(() => CancelSale(sl(), sl()))
      ..registerFactory(() => PassportPhotosPending(sl()))
      ..registerFactory(() => DemoSeeder(inventory: sl(), sales: sl(), saveCar: sl(), sellCar: sl(), addPayment: sl()));
    costs = registerFakeCosts(sl);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openHome(WidgetTester tester) async {
    // Telefon o'lchami (iPhone 14).
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => sl<DemoSeeder>()());
    final notifications = _NoNotifications();
    final reminders = _NoReminders();
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => InventoryBloc(sl())..add(const InventoryStarted())),
          BlocProvider(create: (_) => SalesBloc(sl())..add(const SalesStarted())),
          BlocProvider(
            create: (_) => NotificationsCubit(
              getNotifications: GetNotifications(notifications),
              markRead: MarkNotificationRead(notifications),
              markManyRead: MarkNotificationsRead(notifications),
            ),
          ),
          BlocProvider(
            create: (_) => ReminderCubit(scheduler: reminders, settings: reminders),
          ),
          BlocProvider(
            create: (_) => AuthBloc(login: Login(_NoAuth()), logout: Logout(_NoAuth()), repository: _NoAuth()),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const HomeShell()),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await settle(tester);
  }

  /// Pastki menyudagi bo'lim yozuvi (sahifa sarlavhasida ham shu so'z bo'lishi mumkin — eng pastdagisi olinadi).
  Rect navLabel(WidgetTester tester, String label) {
    final rects = find.text(label).evaluate().map((e) => tester.getRect(find.byWidget(e.widget))).toList()
      ..sort((a, b) => b.top.compareTo(a.top));
    return rects.first;
  }

  /// Ko'rinib turgan sahifa sarlavhasi.
  Rect pageTitle(WidgetTester tester, String title) =>
      tester.getRect(find.descendant(of: find.byType(PageTitle), matching: find.text(title)).hitTestable());

  testWidgets('Mashinalar ↔ Sotish: menyu yozuvlari va sarlavha joyidan siljimaydi', (tester) async {
    await openHome(tester);
    const labels = ['Mashinalar', 'Sotish', 'Mijozlar', 'Foyda'];
    final before = {for (final l in labels) l: navLabel(tester, l)};
    final titleCars = pageTitle(tester, 'Mashinalar');

    for (final tab in ['Sotish', 'Mashinalar', 'Sotish']) {
      await tester.tap(find.text(tab).last);
      await tester.pump();
      // Almashish darhol: birinchi kadrdayoq yangi sahifa to'liq ko'rinadi (yarim shaffof oraliq yo'q).
      expect(find.byType(FadeTransition).hitTestable().evaluate().where((e) => (e.widget as FadeTransition).opacity.value < 1), isEmpty);
      await settle(tester);
      for (final l in labels) {
        expect(navLabel(tester, l), before[l], reason: '"$l" yozuvi "$tab" tanlanganda siljidi');
      }
    }

    final titleSell = pageTitle(tester, 'Sotish');
    expect(titleSell.top, titleCars.top, reason: 'sarlavha balandligi bo‘limlarda bir xil bo‘lishi kerak');
    // Mashinalar sarlavhasi chapida ☰ (Profil) tugmasi bor — shu sabab faqat balandlik bir xil.
  });

  testWidgets('Mijozlar: qidiruv doim bor va ism bo‘yicha saralaydi', (tester) async {
    await openHome(tester);
    await tester.tap(find.text('Mijozlar').last);
    await settle(tester);

    final sales = (await tester.runAsync(() => store.getSales()))!;
    final plan = sales.where((s) => s.isPlan).toList();
    expect(plan.length, greaterThan(1), reason: 'namuna ma’lumotda bir nechta nasiya bo‘lishi kerak');
    final target = plan.first.buyerName;
    final other = plan.firstWhere((s) => s.buyerName != target).buyerName;
    expect(find.text(other), findsWidgets);

    await tester.enterText(
      find.descendant(of: find.byType(SearchBox).hitTestable(), matching: find.byType(TextField)),
      target.split(' ').first,
    );
    await settle(tester);
    expect(find.text(target), findsWidgets);
    expect(find.text(other), findsNothing);

    // Qarzdorlar bo'limida ham qidiruv bor (kechikkan mijoz bo'lsa).
    await tester.tap(find.text('Qarzdorlar'));
    await settle(tester);
    final overdue = plan.where((s) => find.text(s.buyerName).evaluate().isNotEmpty);
    if (overdue.isNotEmpty) expect(find.byType(SearchBox).hitTestable(), findsOneWidget);
  });

  testWidgets('Foyda bo‘limi pastki menyuda: ochilganda xarajatlar yuklanadi', (tester) async {
    await openHome(tester);
    expect(costs.requested, isEmpty, reason: 'bo‘lim ochilmaguncha so‘rov yo‘q');
    await tester.tap(find.text('Foyda').last);
    await settle(tester);
    expect(pageTitle(tester, 'Foyda'), isNotNull);
    expect(find.text('Sotilgan narxi'), findsOneWidget);
    expect(costs.requested, isNotEmpty);
  });
}

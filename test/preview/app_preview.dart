// Butun ilovani brauzerda serversiz ko'rish uchun (namuna ma'lumot bilan, login'siz):
//   flutter build web -t test/preview/app_preview.dart
import 'package:avtosavdo/app/app_refresh.dart';
import 'package:avtosavdo/app/home_shell.dart';
import '../support/demo_seeder.dart';
import 'package:avtosavdo/core/di/injection.dart';
import 'package:avtosavdo/core/network/api_config.dart';
import 'package:avtosavdo/core/services/sms_service.dart';
import 'package:avtosavdo/core/theme/app_theme.dart';
import 'package:avtosavdo/core/widgets/top_toast.dart';
import 'package:avtosavdo/features/auth/domain/entities/app_user.dart';
import 'package:avtosavdo/features/costs/domain/entities/car_expense.dart';
import 'package:avtosavdo/features/costs/domain/entities/overhead.dart';
import 'package:avtosavdo/features/costs/domain/logic/costs.dart' show purchaseExpenseTitle;
import 'package:avtosavdo/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:avtosavdo/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtosavdo/features/sales/domain/repositories/passport_image_repository.dart';
import 'package:avtosavdo/features/sales/domain/repositories/photo_repository.dart';
import 'package:avtosavdo/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtosavdo/features/cars/presentation/bloc/inventory_bloc.dart';
import 'package:avtosavdo/features/notifications/domain/entities/app_notification.dart';
import 'package:avtosavdo/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:avtosavdo/features/notifications/domain/usecases/notification_usecases.dart';
import 'package:avtosavdo/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:avtosavdo/features/reminders/domain/logic/reminders.dart';
import 'package:avtosavdo/features/reminders/domain/repositories/reminder_repository.dart';
import 'package:avtosavdo/features/reminders/presentation/bloc/reminder_cubit.dart';
import 'package:avtosavdo/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtosavdo/features/sales/domain/usecases/sales_usecases.dart';
import 'package:avtosavdo/features/sales/presentation/bloc/sales_bloc.dart';
import 'package:avtosavdo/features/settings/domain/entities/dealer_settings.dart';
import 'package:avtosavdo/features/settings/domain/repositories/settings_repository.dart';
import 'package:avtosavdo/features/settings/domain/usecases/get_settings.dart';
import 'package:avtosavdo/features/settings/domain/usecases/update_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../helpers/fakes.dart';

class _Settings implements SettingsRepository {
  DealerSettings s = const DealerSettings(dealershipName: 'Avto Lux', accountantPhone: '+998901234567');
  @override
  Future<DealerSettings> getSettings() async => s;
  @override
  Future<DealerSettings> updateSettings(DealerSettings v) async => s = v;
}

class _Auth extends Bloc<AuthEvent, AuthState> implements AuthBloc {
  _Auth()
    : super(
        const AuthState(
          status: AuthStatus.authenticated,
          user: AppUser(id: 1, name: 'Avto Lux', phone: '+998940090356', dealershipName: 'Avto Lux'),
        ),
      );
}

class _Notifications implements NotificationsRepository {
  _Notifications(this.saleId);

  final int? saleId;

  @override
  Future<Set<String>> markManyRead(List<String> ids) async => const {};

  @override
  Future<NotificationsPage> getNotifications({int page = 1}) async {
    final now = DateTime.now();
    return (items: [
      for (var i = 0; i < 3; i++)
        AppNotification(
          id: 'p$i',
          title: 'To‘lov qabul qilindi',
          body: 'Mijoz — ${(i + 1) * 500} (Naqd)',
          type: 'payment',
          isRead: false,
          saleId: saleId,
          createdAt: now.subtract(Duration(minutes: 30 * i)),
        ),
      AppNotification(
        id: 'o1',
        title: 'Kechikkan to‘lov',
        body: '2 kishining to‘lovi kechikyapti',
        type: 'overdue',
        isRead: true,
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
    ], hasMore: false);
  }

  @override
  Future<void> markRead(String id) async {}
  @override
  Future<void> registerDevice(String token) async {}
  @override
  Future<void> unregisterDevice(String token) async {}
}

class _NoReminders implements ReminderScheduler, ReminderSettingsRepository {
  ReminderSettings _settings = const ReminderSettings();
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> replaceAll(List<Reminder> reminders) async {}
  @override
  Future<void> showTest() async {}
  @override
  Future<void> showNow(Reminder reminder) async {}
  @override
  Future<void> showInstant({required String title, required String body, int? id}) async {}
  @override
  Future<DateTime?> lastInstantAlert() async => null;
  @override
  Future<void> saveInstantAlert(DateTime day) async {}
  @override
  Future<ReminderSettings> load() async => _settings;
  @override
  Future<void> save(ReminderSettings settings) async => _settings = settings;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = FakeStore();
  final settings = _Settings();
  sl
    ..registerSingleton<ApiConfig>(ApiConfig(isRemoteEnabled: false))
    ..registerSingleton<InventoryRepository>(store)
    ..registerSingleton<SalesRepository>(store)
    ..registerSingleton<PhotoRepository>(FakePhotos())
    ..registerSingleton<PassportImageRepository>(FakePassportImages())
    ..registerSingleton<SmsService>(SmsService())
    ..registerFactory(() => GetSettings(settings))
    ..registerFactory(() => UpdateSettings(settings))
    ..registerFactory(() => SaveCar(sl()))
    ..registerFactory(() => DeleteCar(sl()))
    ..registerFactory(() => SellCar(sl(), sl()))
    ..registerFactory(() => AddPayment(sl()))
    ..registerFactory(() => DeletePayment(sl()))
    ..registerFactory(() => VoidPayment(sl()))
    ..registerFactory(() => CancelSale(sl(), sl()))
    ..registerFactory(() => AttachPassportPhoto(sl(), sl()))
    ..registerFactory(() => UpdatePassportIds(sl()))
    ..registerFactory(() => UpdateSellerPassportIds(sl()))
    ..registerFactory(() => AttachSellerPassportPhoto(sl(), sl()))
    ..registerFactory(() => PassportPhotosPending(sl()))
    ..registerFactory(() => DemoSeeder(inventory: sl(), sales: sl(), saveCar: sl(), sellCar: sl(), addPayment: sl()));
  await sl<DemoSeeder>()();
  _seedCosts(store, registerFakeCosts(sl));
  final reminders = _NoReminders();
  final notifications = _Notifications(store.sales.isEmpty ? null : store.sales.first.id);
  if (Uri.base.queryParameters['light'] != null) appThemeModeNotifier.value = ThemeMode.light;
  // ?shimmer=1 — yangilanish holatini ko'rish uchun (pastga tortish brauzerda sichqoncha bilan ishlamaydi).
  if (Uri.base.queryParameters['shimmer'] != null) appRefreshing.value = true;

  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(create: (_) => _Auth()),
        BlocProvider(create: (_) => InventoryBloc(store)..add(const InventoryStarted())),
        BlocProvider(create: (_) => SalesBloc(store)..add(const SalesStarted())),
        BlocProvider(
          create: (_) => NotificationsCubit(
            getNotifications: GetNotifications(notifications),
            markRead: MarkNotificationRead(notifications),
            markManyRead: MarkNotificationsRead(notifications),
          )..load(),
        ),
        BlocProvider(
          create: (_) => ReminderCubit(scheduler: reminders, settings: reminders)..load(),
        ),
      ],
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: appThemeModeNotifier,
        builder: (context, mode, _) => MaterialApp(
          navigatorKey: appNavigatorKey,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: mode,
          themeAnimationDuration: Duration.zero,
          locale: const Locale('uz'),
          supportedLocales: const [Locale('uz'), Locale('ru'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const HomeShell(),
        ),
      ),
    ),
  );
}

/// Foyda bo'limi uchun namuna: mashinalarning olingan narxi, ta'mir xarajatlari va umumiy xarajatlar.
void _seedCosts(FakeStore store, FakeCosts costs) {
  const extras = ['Ta’mir', 'Bo‘yoq ishlari', 'Hujjat rasmiylashtirish', 'Polirovka va tonirovka'];
  var i = 0;
  for (final car in store.cars) {
    final id = car.id!;
    final sale = store.sales.where((s) => s.carId == id).firstOrNull;
    final price = sale?.price ?? car.price;
    if (price <= 0 || i % 5 == 4) {
      i++;
      continue; // ba'zilarida olingan narxi kiritilmagan
    }
    final purchase = (price * (i.isEven ? 0.86 : 0.93)).round() ~/ 10 * 10;
    costs.expenses[id] = [
      CarExpense(id: 'p$id', carId: id, date: car.createdAt, title: purchaseExpenseTitle, amount: purchase),
      if (i % 3 != 2)
        CarExpense(id: 'x$id', carId: id, date: car.createdAt.add(const Duration(days: 3)), title: extras[i % extras.length], amount: 150 + 50 * (i % 4)),
    ];
    i++;
  }
  final now = DateTime.now();
  for (var m = 0; m < 4; m++) {
    costs.overheads.add(Overhead(id: 'r$m', date: DateTime(now.year, now.month - m, 5), category: 'Ijara', note: 'Avtosalon maydoni', amount: 200));
  }
  costs.overheads.add(Overhead(id: 'a1', date: DateTime(now.year, now.month, 2), category: 'Reklama', note: 'Instagram, OLX', amount: 50));
}

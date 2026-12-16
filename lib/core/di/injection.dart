import 'package:get_it/get_it.dart';

import '../../features/staff/data/repositories/remote_staff_repository.dart';
import '../../features/staff/domain/repositories/staff_repository.dart';
import '../../features/staff/domain/usecases/staff_usecases.dart';
import '../demo/demo_adapter.dart';
import '../events/data_changes.dart';
import '../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../features/cars/data/datasources/car_photos_remote_data_source.dart';
import '../../features/cars/data/datasources/inventory_remote_data_source.dart';
import '../../features/cars/data/repositories/remote_car_photo_repository.dart';
import '../../features/cars/domain/repositories/car_photo_repository.dart';
import '../../features/cars/domain/usecases/car_photo_usecases.dart';
import '../../features/costs/data/datasources/expenses_remote_data_source.dart';
import '../../features/costs/data/repositories/remote_overhead_repository.dart';
import '../../features/reports/data/datasources/reports_remote_data_source.dart';
import '../../features/reports/data/repositories/remote_profit_report_repository.dart';
import '../../features/reports/domain/repositories/profit_report_repository.dart';
import '../../features/reports/domain/usecases/get_profit_report.dart';
import '../../features/costs/data/repositories/remote_car_expenses_repository.dart';
import '../../features/costs/domain/repositories/costs_repositories.dart';
import '../../features/costs/domain/usecases/costs_usecases.dart';
import '../../features/sales/data/datasources/sales_remote_data_source.dart';
import '../../features/sales/data/sale_edit_api.dart';
import '../../features/settings/data/datasources/settings_remote_data_source.dart';
import '../../features/notifications/data/datasources/notifications_remote_data_source.dart';
import '../../features/notifications/data/repositories/firebase_push_gateway.dart';
import '../../features/notifications/data/repositories/notifications_repository_impl.dart';
import '../../features/notifications/domain/repositories/notifications_repository.dart';
import '../../features/notifications/domain/repositories/push_gateway.dart';
import '../../features/notifications/domain/usecases/notification_usecases.dart';
import '../services/push_service.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/sales/data/repositories/device_photo_repository.dart';
import '../../features/reminders/data/repositories/local_reminder_scheduler.dart';
import '../../features/cars/data/repositories/remote_inventory_repository.dart';
import '../../features/sales/data/repositories/remote_passport_image_repository.dart';
import '../../features/sales/data/repositories/remote_sales_repository.dart';
import '../../features/settings/data/repositories/settings_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/cars/domain/repositories/inventory_repository.dart';
import '../../features/sales/domain/repositories/passport_image_repository.dart';
import '../../features/sales/domain/repositories/photo_repository.dart';
import '../../features/reminders/domain/repositories/reminder_repository.dart';
import '../../features/sales/domain/repositories/sales_repository.dart';
import '../../features/settings/domain/repositories/settings_repository.dart';
import '../../features/auth/domain/usecases/change_password.dart';
import '../../features/auth/domain/usecases/get_current_user.dart';
import '../../features/auth/domain/usecases/get_saved_phone.dart';
import '../../features/auth/domain/usecases/login.dart';
import '../../features/auth/domain/usecases/logout.dart';
import '../../features/cars/domain/usecases/inventory_usecases.dart';
import '../../features/sales/domain/usecases/sales_usecases.dart';
import '../../features/settings/domain/usecases/get_settings.dart';
import '../../features/settings/domain/usecases/update_settings.dart';
import '../network/api_client.dart';
import '../network/api_config.dart';
import '../network/session_events.dart';
import '../services/sms_service.dart';
import '../services/voice_service.dart';

final sl = GetIt.instance;

/// Clean Architecture bog'liqliklari.
///
/// Qatlamlar: Presentation (BLoC) → Domain (use case, repository interfeysi) → Data (repository, data source) → Core (Dio).
/// Barcha ma'lumot serverda (backend API); telefonda faqat internetsiz ko'rish uchun nusxa ([OfflineCache]).
Future<void> configureDependencies() async {
  // ---- Core: tarmoq ----
  final apiConfig = ApiConfig();
  await apiConfig.init();
  sl
    ..registerSingleton<ApiConfig>(apiConfig)
    ..registerLazySingleton(SessionEvents.new)
    ..registerLazySingleton<ApiClient>(
      () => ApiClient(config: sl(), session: sl(), dio: sl<ApiConfig>().isConfigured ? null : DemoAdapter.dio(sl<ApiConfig>().timeout)),
    );

  // ---- Data: manbalar ----
  sl
    ..registerLazySingleton<AuthRemoteDataSource>(() => AuthRemoteDataSourceImpl(sl()))
    ..registerLazySingleton<InventoryRemoteDataSource>(() => InventoryRemoteDataSourceImpl(sl()))
    ..registerLazySingleton<CarPhotosRemoteDataSource>(() => CarPhotosRemoteDataSourceImpl(sl()))
    ..registerLazySingleton<SalesRemoteDataSource>(() => SalesRemoteDataSourceImpl(sl()))
    ..registerLazySingleton<SettingsRemoteDataSource>(() => SettingsRemoteDataSourceImpl(sl()))
    ..registerLazySingleton<NotificationsRemoteDataSource>(() => NotificationsRemoteDataSourceImpl(sl()))
    ..registerLazySingleton<ExpensesRemoteDataSource>(() => ExpensesRemoteDataSourceImpl(sl()))
    ..registerLazySingleton<ReportsRemoteDataSource>(() => ReportsRemoteDataSourceImpl(sl()))
    ..registerLazySingleton(DataChanges.new);

  // ---- Data: repozitoriylar ----
  sl
    ..registerLazySingleton<InventoryRepository>(() => RemoteInventoryRepository(remote: sl(), changes: sl()))
    ..registerLazySingleton<CarPhotoRepository>(() => RemoteCarPhotoRepository(remote: sl(), changes: sl(), device: sl()))
    ..registerLazySingleton<SalesRepository>(
      () => RemoteSalesRepository(remote: sl(), changes: sl(), deviceToken: () => sl<PushService>().currentToken),
    )
    ..registerLazySingleton<CarExpensesRepository>(() => RemoteCarExpensesRepository(remote: sl(), changes: sl()))
    ..registerLazySingleton<OverheadRepository>(() => RemoteOverheadRepository(sl()))
    ..registerLazySingleton<ProfitReportRepository>(() => RemoteProfitReportRepository(sl()))
    ..registerLazySingleton<StaffRepository>(() => RemoteStaffRepository(sl()))
    ..registerLazySingleton<AuthRepository>(() => AuthRepositoryImpl(remote: sl(), config: sl(), session: sl()))
    ..registerLazySingleton<SettingsRepository>(() => SettingsRepositoryImpl(remote: sl(), config: sl()))
    ..registerLazySingleton<NotificationsRepository>(() => NotificationsRepositoryImpl(remote: sl(), config: sl()))
    ..registerLazySingleton(PushService.new)
    ..registerLazySingleton<PushGateway>(() => FirebasePushGateway(sl()))
    ..registerLazySingleton(SmsService.new)
    ..registerLazySingleton<PhotoRepository>(DevicePhotoRepository.new)
    ..registerLazySingleton<PassportImageRepository>(() => RemotePassportImageRepository(client: sl(), config: sl()))
    ..registerLazySingleton<ReminderScheduler>(LocalReminderScheduler.new)
    ..registerLazySingleton<ReminderSettingsRepository>(PrefsReminderSettingsRepository.new)
    ..registerLazySingleton<VoiceService>(VoiceService.new);

  // ---- Domain: use case'lar ----
  sl
    // Kirish va sozlamalar
    ..registerFactory(() => Login(sl()))
    ..registerFactory(() => Logout(sl(), () => sl<UnregisterPushDevice>()()))
    ..registerFactory(() => GetCurrentUser(sl()))
    ..registerFactory(() => GetSavedPhone(sl()))
    ..registerFactory(() => ChangePassword(sl()))
    ..registerFactory(() => GetSettings(sl()))
    ..registerFactory(() => UpdateSettings(sl()))
    // Kassa
    // Bildirishnomalar va push
    ..registerFactory(() => GetNotifications(sl()))
    ..registerFactory(() => MarkNotificationRead(sl()))
    ..registerFactory(() => MarkNotificationsRead(sl()))
    ..registerLazySingleton(() => RegisterPushDevice(sl(), sl()))
    ..registerFactory(() => UnregisterPushDevice(sl(), sl(), sl()))
    // Mashinalar
    ..registerFactory(() => SaveCar(sl()))
    ..registerFactory(() => DeleteCar(sl()))
    ..registerFactory(() => UpdateSellerPassportIds(sl()))
    ..registerFactory(() => AttachSellerPassportPhoto(sl(), sl()))
    ..registerFactory(() => GetCarPhotos(sl()))
    ..registerFactory(() => AddCarPhoto(sl(), sl()))
    ..registerFactory(() => DeleteCarPhoto(sl()))
    ..registerFactory(() => LoadCarPhotoImage(sl()))
    ..registerFactory(() => MoveLocalCarPhotos(sl()))
    // Foyda va xarajatlar
    ..registerFactory(() => GetCarExpenses(sl()))
    ..registerFactory(() => LoadCarsExpenses(sl()))
    ..registerFactory(() => AddCarExpense(sl()))
    ..registerFactory(() => DeleteCarExpense(sl()))
    ..registerFactory(() => SetPurchasePrice(sl()))
    ..registerFactory(() => GetOverheads(sl()))
    ..registerFactory(() => AddOverhead(sl()))
    ..registerFactory(() => DeleteOverhead(sl()))
    // Hisobotlar: davr foydasi va kassa — serverdan (BL-01)
    ..registerFactory(() => GetProfitReport(sl()))
    // Sotuv va to'lovlar
    ..registerFactory(() => SellCar(sl(), sl()))
    ..registerFactory(() => AddPayment(sl()))
    ..registerFactory(() => DeletePayment(sl()))
    ..registerFactory(() => VoidPayment(sl()))
    ..registerFactory(() => CancelSale(sl(), sl()))
    ..registerFactory(() => PublicDebtLink(sl()))
    ..registerFactory(() => ManageStaff(sl()))
    ..registerFactory(() => AttachPassportPhoto(sl(), sl()))
    ..registerFactory(() => UpdatePassportIds(sl()))
    ..registerFactory(() => SaleEditApi(sl(), sl()))
    ..registerFactory(() => PassportPhotosPending(sl()));
}

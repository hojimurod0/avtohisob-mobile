// Brauzerda dizaynni ko'rish uchun: SQLite o'rniga xotiradagi repozitoriy.
//   flutter run -d chrome -t test/preview/main_preview.dart
// Ma'lumot saqlanmaydi, har ochilganda namuna ma'lumot qayta yuklanadi.
import 'package:avtohisob/core/di/injection.dart';
import 'package:avtohisob/core/network/api_config.dart';
import 'package:avtohisob/core/services/voice_service.dart';
import '../support/demo_seeder.dart';
import 'package:avtohisob/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtohisob/features/reminders/domain/logic/reminders.dart';
import 'package:avtohisob/features/sales/domain/repositories/passport_image_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/photo_repository.dart';
import 'package:avtohisob/features/reminders/domain/repositories/reminder_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtohisob/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtohisob/features/sales/domain/usecases/sales_usecases.dart';
import 'package:avtohisob/app/app.dart';
import 'package:flutter/material.dart';

import '../helpers/fakes.dart';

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
  final reminders = _NoReminders();
  sl
    // Login ekrani backend sozlamasini o'qiydi; preview faqat lokal (offline) rejimda ishlaydi.
    ..registerSingleton<ApiConfig>(ApiConfig())
    ..registerSingleton<InventoryRepository>(store)
    ..registerSingleton<SalesRepository>(store)
    ..registerSingleton<PhotoRepository>(FakePhotos())
    ..registerSingleton<PassportImageRepository>(FakePassportImages())
    ..registerSingleton<ReminderScheduler>(reminders)
    ..registerSingleton<ReminderSettingsRepository>(reminders)
    ..registerSingleton<VoiceService>(VoiceService())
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
  registerFakeCosts(sl);
  registerFakeCarPhotos(sl);
  await sl<DemoSeeder>()();
  runApp(const AvtoHisobApp());
}

import '../logic/reminders.dart';

/// Telefon bildirishnomalari (ovozli eslatmalar).
abstract interface class ReminderScheduler {
  /// Ruxsat so'raydi (Android 13+). Ruxsat berilsa true.
  Future<bool> requestPermission();

  /// Oldingi eslatmalarni o'chirib, yangilarini rejalashtiradi.
  Future<void> replaceAll(List<Reminder> reminders);

  /// Hozir sinov xabarini ko'rsatadi (ovozni tekshirish uchun).
  Future<void> showTest();

  /// Xabarni darhol ko'rsatadi.
  Future<void> showNow(Reminder reminder);

  /// Darhol xabar chiqarish (mashina qo'shilganda, sotilganda, to'lovda va h.k.).
  Future<void> showInstant({required String title, required String body, int? id});
}

/// Eslatma sozlamalari (yoqilgan/o'chirilgan, vaqti).
abstract interface class ReminderSettingsRepository {
  Future<ReminderSettings> load();

  Future<void> save(ReminderSettings settings);

  /// Darhol kechikish xabari oxirgi marta qachon ko'rsatilgan (kuniga bir marta).
  Future<DateTime?> lastInstantAlert();

  Future<void> saveInstantAlert(DateTime day);
}

import '../entities/app_notification.dart';

/// Bildirishnomalarning bitta sahifasi: [hasMore] — serverda keyingi sahifa bor.
typedef NotificationsPage = ({List<AppNotification> items, bool hasMore});

abstract interface class NotificationsRepository {
  /// Bir sahifadagi xabarlar soni.
  static const pageSize = 50;

  /// [page] — 1 dan boshlanadi; yangilari birinchi.
  Future<NotificationsPage> getNotifications({int page = 1});

  Future<void> markRead(String id);

  /// Bir nechta xabarni o'qildi qiladi. Serverga yetmay qolganlarining id lari qaytadi.
  Future<Set<String>> markManyRead(List<String> ids);

  Future<void> registerDevice(String token);

  Future<void> unregisterDevice(String token);
}

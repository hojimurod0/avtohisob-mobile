import '../entities/app_notification.dart';

/// Bildirishnomalarning bitta sahifasi: [hasMore] — serverda keyingi sahifa bor.
/// [unreadCount] — serverdagi BARCHA o'qilmaganlar soni (faqat 1-sahifada; eski server bermasa — null,
/// u holda yuklangan xabarlardan sanaladi).
typedef NotificationsPage = ({List<AppNotification> items, bool hasMore, int? unreadCount});

abstract interface class NotificationsRepository {
  /// Bir sahifadagi xabarlar soni.
  static const pageSize = 50;

  /// [page] — 1 dan boshlanadi; yangilari birinchi.
  Future<NotificationsPage> getNotifications({int page = 1});

  Future<void> markRead(String id);

  /// "Hammasi o'qildi": serverdagi BARCHA xabarlarni (yuklanmaganlarini ham) o'qildi qiladi — [ids] bo'sh bo'lsa ham.
  /// `read-all` yo'q eski serverda faqat [ids] bittalab yuboriladi. Serverga yetmay qolganlarining id lari qaytadi.
  Future<Set<String>> markManyRead(List<String> ids);

  Future<void> registerDevice(String token);

  Future<void> unregisterDevice(String token);
}

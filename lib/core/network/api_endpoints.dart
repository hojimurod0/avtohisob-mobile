import './json_parsers.dart';

/// Backend REST API yo'llari (server manzili — [ApiConfig.defaultBaseUrl]).
abstract final class ApiEndpoints {
  // Auth
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String refresh = '/auth/refresh';
  static const String me = '/auth/me';
  static const String logout = '/auth/logout';
  static const String password = '/auth/change-password';

  // Mashinalar va xarajatlar
  static const String cars = '/cars';
  static String car(int id) => '/cars/${IdRegistry.toUuid(id)}';
  // Kimdan olingani pasport rasmi (v1.6.0): POST — yuklash, GET — ko'rish (token bilan).
  static String carSellerPassportPhoto(int id) => '/cars/${IdRegistry.toUuid(id)}/passport-photo';
  static String carSellerPassportPhotoBack(int id) => '/cars/${IdRegistry.toUuid(id)}/passport-photo-back';
  // Mashina rasmlari: GET — ro'yxat, POST — qo'shish (multipart `photo`); bittasi: GET — fayl, DELETE — o'chirish.
  static String carPhotos(int carId) => '/cars/${IdRegistry.toUuid(carId)}/photos';
  static String carPhoto(int carId, String photoId) => '${carPhotos(carId)}/${Uri.encodeComponent(photoId)}';
  // Mashina xarajatlari (olingan narx ham — "Mashina olingan narxi" yozuvi): GET — ro'yxat, POST — qo'shish.
  static String carExpenses(int carId) => '/cars/${IdRegistry.toUuid(carId)}/expenses';
  // Xarajat identifikatori serverdagidek (satr) yuboriladi.
  static String expense(String id) => '/expenses/${Uri.encodeComponent(id)}';

  // Umumiy xarajatlar (ijara, oylik...): GET — ro'yxat, POST — qo'shish, DELETE — o'chirish.
  static const String overheads = '/overheads';
  static String overhead(String id) => '/overheads/${Uri.encodeComponent(id)}';

  // Hisobotlar: davr bo'yicha foyda, sof foyda va kassa (BL-01, faqat egasi) — `?from=YYYY-MM-DD&to=YYYY-MM-DD`.
  static const String reportsProfit = '/reports/profit';

  // Sotuvlar
  static const String sales = '/sales';
  static const String salesPreview = '/sales/preview';
  // Avvalgi mashina (ilovadan oldin sotilgan): mashina + sotuv + jadval bitta so'rovda.
  static String sale(int id) => '/sales/${IdRegistry.toUuid(id)}';
  static String salePassport(int id) => '/sales/${IdRegistry.toUuid(id)}/passport';
  static String salePassportPhoto(int id) => '/sales/${IdRegistry.toUuid(id)}/passport-photo';
  static String salePassportPhotoBack(int id) => '/sales/${IdRegistry.toUuid(id)}/passport-photo-back';
  static String saleCancel(int id) => '/sales/${IdRegistry.toUuid(id)}/cancel';
  // Mijozga ochiq qarz havolasi (v2): POST — yaratish (bor bo'lsa o'sha), DELETE — bekor qilish.
  static String salePublicLink(int id) => '/sales/${IdRegistry.toUuid(id)}/public-link';
  static String salePayments(int saleId) => '/sales/${IdRegistry.toUuid(saleId)}/payments';

  // To'lovlar
  static const String payments = '/payments';
  static String paymentVoid(int id) => '/payments/${IdRegistry.toUuid(id)}/void';
  static String paymentReceipt(int id) => '/payments/${IdRegistry.toUuid(id)}/receipt';

  // Mijozlar va hisobotlar
  static const String clients = '/clients';
  static const String debtors = '/debtors';

  // Sozlamalar va qurilmalar
  static const String settings = '/settings';
  static const String devices = '/devices';
  static String device(String token) => '/devices/${Uri.encodeComponent(token)}';

  // Xodimlar (v2, faqat egasi): GET — ro'yxat, POST — qo'shish; bittasi: PATCH — tahrir/blok, reset-pin.
  static const String staff = '/staff';
  static String staffMember(String id) => '/staff/${Uri.encodeComponent(id)}';
  static String staffResetPin(String id) => '/staff/${Uri.encodeComponent(id)}/reset-pin';

  // Bildirishnomalar
  static const String notifications = '/notifications';
  static String notificationRead(String id) => '/notifications/$id/read';
  static const String notificationsReadAll = '/notifications/read-all';
  static const String notificationsUnreadCount = '/notifications/unread-count';
}

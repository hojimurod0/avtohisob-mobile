import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../models/notification_dto.dart';

abstract interface class NotificationsRemoteDataSource {
  /// Bitta sahifa (eng yangilari birinchi).
  Future<List<NotificationDto>> getNotifications({int page = 1, int limit = 50});

  Future<void> markRead(String id);

  /// Dilerning barcha o'qilmagan xabarlari soni (`GET /notifications/unread-count`).
  Future<int?> getUnreadCount();

  /// Hammasini bitta so'rovda o'qildi qilish (`POST /notifications/read-all`; eski serverda 404).
  Future<void> markAllRead();

  /// FCM tokenini serverga yozadi (login va token yangilanganda).
  Future<void> registerDevice({required String token, required String platform, required String appVersion});

  /// Logout da token o'chiriladi — boshqa foydalanuvchi xabarlarini olmaslik uchun.
  Future<void> unregisterDevice(String token);
}

class NotificationsRemoteDataSourceImpl implements NotificationsRemoteDataSource {
  const NotificationsRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  @override
  Future<List<NotificationDto>> getNotifications({int page = 1, int limit = 50}) async => ApiClient.extractList(
    // group=payments (v1.4): bir shartnomaning bir kundagi to'lovlari server tomonidan bitta yozuvga yig'iladi.
    // Eski server parametrni e'tiborsiz qoldiradi — u holda ilova o'zi guruhlaydi.
    await _client.get(ApiEndpoints.notifications, query: {'page': page, 'limit': limit, 'group': 'payments'}),
  ).map(NotificationDto.fromJson).toList();

  @override
  Future<int?> getUnreadCount() async {
    final value = ApiClient.extractMap(await _client.get(ApiEndpoints.notificationsUnreadCount, cache: false))['unread_count'];
    return value is num ? value.toInt() : int.tryParse('$value');
  }

  @override
  Future<void> markRead(String id) => _client.post(ApiEndpoints.notificationRead(id));

  @override
  Future<void> markAllRead() => _client.post(ApiEndpoints.notificationsReadAll);

  @override
  Future<void> registerDevice({required String token, required String platform, required String appVersion}) =>
      _client.post(ApiEndpoints.devices, body: {'token': token, 'platform': platform, 'app_version': appVersion});

  @override
  Future<void> unregisterDevice(String token) => _client.delete(ApiEndpoints.device(token));
}

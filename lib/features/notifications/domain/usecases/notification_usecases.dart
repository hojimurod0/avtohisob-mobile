import '../../../../core/services/push_service.dart';
import '../repositories/notifications_repository.dart';

class GetNotifications {
  const GetNotifications(this._repo);

  final NotificationsRepository _repo;

  Future<NotificationsPage> call({int page = 1}) => _repo.getNotifications(page: page);
}

class MarkNotificationRead {
  const MarkNotificationRead(this._repo);

  final NotificationsRepository _repo;

  Future<void> call(String id) => _repo.markRead(id);
}

/// Bir nechta (yoki hamma) xabarni o'qildi qiladi; serverga yetmay qolganlarining id lari qaytadi.
class MarkNotificationsRead {
  const MarkNotificationsRead(this._repo);

  final NotificationsRepository _repo;

  Future<Set<String>> call(List<String> ids) => _repo.markManyRead(ids);
}

/// Login dan keyin: FCM tokenini olib serverga yozadi (`POST /devices`).
/// Token yangilansa, qayta yozadi. Firebase sozlanmagan bo'lsa hech narsa qilmaydi.
class RegisterPushDevice {
  RegisterPushDevice(this._repo, this._push);

  final NotificationsRepository _repo;
  final PushService _push;
  bool _listening = false;

  /// Serverga yozilgan token (logout da o'chirish uchun).
  String? lastToken;

  /// Server shu telefonga push yubora oladi.
  bool get isActive => lastToken != null;

  Future<String?> call() async {
    final token = await _push.token();
    if (token == null) return null;
    await _repo.registerDevice(token);
    lastToken = token;
    if (!_listening) {
      _listening = true;
      _push.onTokenRefresh.listen((fresh) async {
        try {
          await _repo.registerDevice(fresh);
          lastToken = fresh;
          _push.currentToken = fresh;
        } catch (_) {}
      });
    }
    return token;
  }
}

/// Logout dan oldin: tokenni serverdan o'chiradi (`DELETE /devices/:token`).
class UnregisterPushDevice {
  const UnregisterPushDevice(this._repo, this._push, this._register);

  final NotificationsRepository _repo;
  final PushService _push;
  final RegisterPushDevice _register;

  Future<void> call() async {
    final token = _register.lastToken;
    if (token == null) return;
    try {
      await _repo.unregisterDevice(token);
    } catch (_) {
      // Server javob bermasa ham chiqish to'xtamasin.
    }
    _register.lastToken = null;
    await _push.deleteToken();
  }
}

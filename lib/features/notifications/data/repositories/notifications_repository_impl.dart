import 'package:flutter/foundation.dart';

import '../../../../core/constants/app_info.dart';
import '../../../../core/network/api_config.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/api_guard.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../datasources/notifications_remote_data_source.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  NotificationsRepositoryImpl({required NotificationsRemoteDataSource remote, required ApiConfig config})
    : _remote = remote,
      _config = config;

  final NotificationsRemoteDataSource _remote;
  final ApiConfig _config;

  bool get _online => _config.isRemoteEnabled && _config.isAuthenticated;

  @override
  Future<NotificationsPage> getNotifications({int page = 1}) async {
    if (!_online) return (items: const <AppNotification>[], hasMore: false, unreadCount: null);
    return guardApi(() async {
      const limit = NotificationsRepository.pageSize;
      // 1-sahifa bilan birga umumiy o'qilmaganlar soni: ro'yxat 50 ta bilan cheklangan, belgi esa hammasini ko'rsatsin.
      final count = page == 1 ? _unreadCount() : Future<int?>.value();
      final dtos = await _remote.getNotifications(page: page, limit: limit);
      // To'liq sahifa kelsa — keyingisi bo'lishi mumkin ("va'da" xabarlari olib tashlanishidan oldin sanaladi).
      return (
        items: dtos.map((e) => e.toEntity()).where((n) => !_isPromise(n)).toList(),
        hasMore: dtos.length >= limit,
        unreadCount: await count,
      );
    });
  }

  /// Eski server (yo'l yo'q) yoki xato — null: ilova yuklangan xabarlardan sanaydi.
  Future<int?> _unreadCount() async {
    try {
      return await _remote.getUnreadCount();
    } catch (_) {
      return null;
    }
  }

  /// Ilovada "to'lashga va'da" yo'q — server shunday xabar yuborsa ham ko'rsatilmaydi.
  static bool _isPromise(AppNotification n) {
    // Tutuq belgisining har xil yozilishi (' ’ ‘ ʼ ʻ `) olib tashlanadi: "va’dasi" → "vadasi".
    final text = '${n.title} ${n.body}'.toLowerCase().replaceAll(RegExp('[\'’‘ʼʻ`]'), '');
    return n.type.toLowerCase().contains('promise') || text.contains('vada');
  }

  @override
  Future<void> markRead(String id) async {
    if (!_online) return;
    await guardApi(() => _remote.markRead(id));
  }

  /// `read-all` ni qo'llamaydigan server: keyingi safar to'g'ridan-to'g'ri bittalab yuboriladi.
  bool _readAllMissing = false;

  /// Server daqiqasiga 100 ta so'rovga ruxsat beradi: bittalab yuborilganda 5 tadan, oralig'ida pauza bilan,
  /// chegaraga yetsa (429) to'xtaydi — qolganlari o'qilmagan bo'lib qoladi va keyin yana belgilanadi.
  @override
  Future<Set<String>> markManyRead(List<String> ids) async {
    if (!_online) return const {};
    // Bitta yoki 0 ta yuklangan o'qilmagan bo'lsa ham "read-all": 1-sahifadan tashqarida o'qilmaganlar qolishi mumkin.
    if (!_readAllMissing) {
      try {
        await _remote.markAllRead();
        return const {};
      } on NotFoundException {
        _readAllMissing = true;
      } on ApiException catch (e) {
        if (e.statusCode != 405) return ids.toSet();
        _readAllMissing = true;
      }
    }
    final failed = <String>{};
    for (var i = 0; i < ids.length; i += _chunk) {
      if (i > 0) await Future<void>.delayed(_pause);
      final chunk = ids.skip(i).take(_chunk).toList();
      var limited = false;
      await Future.wait([
        for (final id in chunk)
          _remote.markRead(id).catchError((Object e) {
            failed.add(id);
            if (e is TooManyRequestsException) limited = true;
          }),
      ]);
      if (limited) {
        failed.addAll(ids.skip(i + _chunk));
        break;
      }
    }
    return failed;
  }

  static const _chunk = 5;
  static const _pause = Duration(milliseconds: 600);

  @override
  Future<void> registerDevice(String token) async {
    if (!_online) return;
    final platform = defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
    await guardApi(() => _remote.registerDevice(token: token, platform: platform, appVersion: AppInfo.version));
  }

  @override
  Future<void> unregisterDevice(String token) async {
    if (!_online) return;
    await guardApi(() => _remote.unregisterDevice(token));
  }
}

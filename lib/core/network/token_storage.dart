import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Access va refresh tokenlarni xavfsiz saqlaydi (Android Keystore / Windows DPAPI).
/// So'rovlar tez ishlashi uchun qiymatlar xotirada ham turadi.
class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();

  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';

  final FlutterSecureStorage _storage;

  String? _access;
  String? _refresh;

  String? get accessToken => _access;
  String? get refreshToken => _refresh;
  bool get hasSession => (_access ?? '').isNotEmpty;

  Future<void> load() async {
    try {
      _access = await _storage.read(key: _accessKey);
      _refresh = await _storage.read(key: _refreshKey);
    } catch (e) {
      // Ba'zi qurilmalarda kalitlar ombori buzilgan bo'lishi mumkin: qayta login so'raladi.
      debugPrint('[TokenStorage] o‘qib bo‘lmadi: $e');
      _access = null;
      _refresh = null;
    }
  }

  Future<void> save({required String accessToken, String? refreshToken}) async {
    _access = accessToken;
    if (refreshToken != null && refreshToken.isNotEmpty) _refresh = refreshToken;
    try {
      await _storage.write(key: _accessKey, value: _access);
      if (_refresh != null) await _storage.write(key: _refreshKey, value: _refresh);
    } catch (e) {
      debugPrint('[TokenStorage] yozib bo‘lmadi: $e');
    }
  }

  Future<void> clear() async {
    _access = null;
    _refresh = null;
    try {
      await _storage.delete(key: _accessKey);
      await _storage.delete(key: _refreshKey);
    } catch (e) {
      debugPrint('[TokenStorage] o‘chirib bo‘lmadi: $e');
    }
  }
}

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/network/api_config.dart';
import '../../../../core/network/offline_cache.dart';
import '../../../../core/network/session_events.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';
import '../models/auth_dto.dart';
import '../../../../core/network/api_guard.dart';

/// Server rejimida backend (JWT), oflayn rejimda telefondagi PIN (standart: 7777).
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required AuthRemoteDataSource remote, required ApiConfig config, required SessionEvents session})
    : _remote = remote,
      _config = config,
      _session = session;

  final AuthRemoteDataSource _remote;
  final ApiConfig _config;
  final SessionEvents _session;

  static const _pinKey = 'auth.user_pin';
  static const _phoneKey = 'auth.user_phone';
  static const _nameKey = 'auth.user_name';
  static const _dealershipKey = 'auth.dealership_name';
  static const _defaultPin = '7777';

  @override
  Stream<void> get sessionExpired => _session.expired;

  @override
  Future<AppUser> login({required String phone, required String pin}) async {
    if (!_config.isRemoteEnabled) return _localLogin(phone, pin);
    return guardApi(() async {
      final dto = await _remote.login(LoginRequestDto(phone: phone, password: pin));
      final access = dto.effectiveAccessToken;
      if (access == null || access.isEmpty) throw const AppFailure('Server token qaytarmadi. Qayta urinib ko‘ring');
      await _config.tokens.save(accessToken: access, refreshToken: dto.refreshToken);
      await _savePhone(phone);
      final user = dto.toEntity();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_nameKey, user.name);
      await prefs.setString(_dealershipKey, user.dealershipName);
      return user;
    });
  }

  Future<AppUser> _localLogin(String phone, String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_pinKey) ?? _defaultPin;
    if (pin != saved) throw const AppFailure('Telefon raqam yoki parol noto‘g‘ri');
    await _savePhone(phone);
    return AppUser(id: 0, name: 'Diler', phone: phone);
  }

  @override
  Future<String?> savedPhone() async => (await SharedPreferences.getInstance()).getString(_phoneKey);

  @override
  Future<void> savePhone(String phone) => _savePhone(phone);

  Future<void> _savePhone(String phone) async => (await SharedPreferences.getInstance()).setString(_phoneKey, phone);

  @override
  Future<void> logout() async {
    if (_config.isRemoteEnabled && _config.isAuthenticated) {
      try {
        await _remote.logout(refreshToken: _config.tokens.refreshToken);
      } catch (_) {
        // Server javob bermasa ham, telefondagi sessiya yopiladi.
      }
    }
    await _config.clearAuth();
    // Telefondagi internetsiz nusxa ham o'chiriladi — keyingi foydalanuvchi ko'rmasin.
    await OfflineCache.clear();
  }

  @override
  Future<void> saveDealershipName(String name) async => (await SharedPreferences.getInstance()).setString(_dealershipKey, name);

  @override
  bool get hasSession => _config.isRemoteEnabled && _config.isAuthenticated;

  @override
  Future<AppUser?> savedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString(_phoneKey);
    if (phone == null || phone.isEmpty) return null;
    return AppUser(id: 0, name: prefs.getString(_nameKey) ?? '', phone: phone, dealershipName: prefs.getString(_dealershipKey) ?? '');
  }

  @override
  Future<AppUser?> currentUser() async {
    if (!_config.isRemoteEnabled || !_config.isAuthenticated) return null;
    try {
      return (await _remote.me()).toEntity();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> changePassword({required String oldPin, required String newPin}) async {
    if (_config.isRemoteEnabled) {
      return guardApi(() async {
        final data = await _remote.changePassword(ChangePasswordRequestDto(oldPassword: oldPin, newPassword: newPin));
        // Parol almashganda server boshqa qurilmalardagi sessiyalarni yopadi; shu telefon yangi tokenlar bilan qoladi.
        final access = (data['access_token'] ?? data['token'])?.toString();
        if (access != null && access.isNotEmpty) {
          await _config.tokens.save(accessToken: access, refreshToken: data['refresh_token']?.toString());
        }
      });
    }
    final prefs = await SharedPreferences.getInstance();
    if (oldPin != (prefs.getString(_pinKey) ?? _defaultPin)) throw const AppFailure('Joriy parol noto‘g‘ri');
    await prefs.setString(_pinKey, newPin);
  }
}

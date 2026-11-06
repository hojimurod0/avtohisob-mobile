import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/api_config.dart';
import '../../domain/entities/dealer_settings.dart';
import '../../domain/repositories/settings_repository.dart';
import '../datasources/settings_remote_data_source.dart';
import '../models/settings_dto.dart';
import '../../../../core/network/api_guard.dart';

/// Dilerlik sozlamalari: server rejimida backend, oflayn rejimda telefon xotirasi.
class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl({required SettingsRemoteDataSource remote, required ApiConfig config}) : _remote = remote, _config = config;

  final SettingsRemoteDataSource _remote;
  final ApiConfig _config;

  static const _accountantKey = 'accountant.phone';

  @override
  Future<DealerSettings> getSettings() async {
    if (_config.isRemoteEnabled) {
      final s = await guardApi(() async => (await _remote.getSettings()).toEntity());
      // Hisobchi raqami oflayn ham kerak (SMS tugmasi): telefonda ham saqlanadi.
      await (await SharedPreferences.getInstance()).setString(_accountantKey, s.accountantPhone);
      return s;
    }
    final prefs = await SharedPreferences.getInstance();
    return DealerSettings(accountantPhone: prefs.getString(_accountantKey) ?? '');
  }

  @override
  Future<DealerSettings> updateSettings(DealerSettings settings) async {
    await (await SharedPreferences.getInstance()).setString(_accountantKey, settings.accountantPhone);
    if (!_config.isRemoteEnabled) return settings;
    return guardApi(() async => (await _remote.updateSettings(SettingsDto.fromEntity(settings))).toEntity());
  }
}

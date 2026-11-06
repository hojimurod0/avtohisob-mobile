import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../models/settings_dto.dart';

abstract interface class SettingsRemoteDataSource {
  Future<SettingsDto> getSettings();

  Future<SettingsDto> updateSettings(SettingsDto settings);
}

class SettingsRemoteDataSourceImpl implements SettingsRemoteDataSource {
  const SettingsRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  @override
  Future<SettingsDto> getSettings() async => SettingsDto.fromJson(ApiClient.extractMap(await _client.get(ApiEndpoints.settings)));

  @override
  Future<SettingsDto> updateSettings(SettingsDto settings) async =>
      SettingsDto.fromJson(ApiClient.extractMap(await _client.put(ApiEndpoints.settings, body: settings.toJson())));
}

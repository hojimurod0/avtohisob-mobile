import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../models/auth_dto.dart';

abstract interface class AuthRemoteDataSource {
  Future<AuthUserDto> login(LoginRequestDto request);

  Future<AuthUserDto> me();

  Future<void> logout({String? refreshToken});

  /// Javob: `{access_token, refresh_token}` — server eski sessiyalarni yopib, shu qurilmaga yangi tokenlar beradi.
  Future<Map<String, dynamic>> changePassword(ChangePasswordRequestDto request);
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  const AuthRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  @override
  Future<AuthUserDto> login(LoginRequestDto request) async =>
      AuthUserDto.fromJson(ApiClient.extractMap(await _client.post(ApiEndpoints.login, body: request.toJson())));

  @override
  Future<AuthUserDto> me() async => AuthUserDto.fromJson(ApiClient.extractMap(await _client.get(ApiEndpoints.me)));

  @override
  Future<void> logout({String? refreshToken}) => _client.post(ApiEndpoints.logout, body: {'refresh_token': ?refreshToken});

  @override
  Future<Map<String, dynamic>> changePassword(ChangePasswordRequestDto request) async =>
      ApiClient.extractMap(await _client.put(ApiEndpoints.password, body: request.toJson()));
}

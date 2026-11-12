import '../../../../core/services/push_service.dart';
import '../../domain/repositories/push_gateway.dart';

/// [PushGateway] ning Firebase/PushService orqali realizatsiyasi.
class FirebasePushGateway implements PushGateway {
  const FirebasePushGateway(this._service);

  final PushService _service;

  @override
  Stream<String> get onTokenRefresh => _service.onTokenRefresh;

  @override
  String? get currentToken => _service.currentToken;

  @override
  set currentToken(String? value) => _service.currentToken = value;

  @override
  Future<String?> token() => _service.token();

  @override
  Future<void> deleteToken() => _service.deleteToken();
}


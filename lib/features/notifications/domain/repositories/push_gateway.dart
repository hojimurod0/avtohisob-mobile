/// Push token olish va yangilash uchun domen interfeysi (Firebase'ga to'g'ridan-to'g'ri bog'lanmaslik uchun).
abstract interface class PushGateway {
  Stream<String> get onTokenRefresh;
  String? get currentToken;
  set currentToken(String? value);

  Future<String?> token();
  Future<void> deleteToken();
}


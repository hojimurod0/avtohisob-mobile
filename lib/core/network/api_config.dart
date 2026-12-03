import './token_storage.dart';

/// Backend konfiguratsiyasi: server manzili, vaqt chegaralari va tokenlar.
class ApiConfig {
  ApiConfig({
    String baseUrl = defaultBaseUrl,
    this.timeout = const Duration(seconds: 20),
    this.isRemoteEnabled = true,
    TokenStorage? tokens,
  }) : _baseUrl = _cleanUrl(baseUrl),
       tokens = tokens ?? TokenStorage();

  /// Server manzili kodda yozilmaydi — yig'ishda beriladi:
  /// `flutter run --dart-define-from-file=env/prod.json` (fayl: `{"API_BASE_URL": "https://.../api/v1"}`).
  /// Server ko'chsa, faqat shu fayl o'zgaradi.
  static const String defaultBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Manzil berilmagan (yig'ishda `--dart-define-from-file` unutilgan).
  bool get isConfigured => _baseUrl.isNotEmpty;

  /// Server manzili berilmagan yig'ma (APK) demo rejimda ishlaydi: ilova ichidagi namunaviy "server" ([DemoAdapter]).
  static const bool isDemoBuild = defaultBaseUrl == '';

  /// Demo rejimda kirish ma'lumotlari (login ekranida ko'rsatiladi va to'ldiriladi).
  static const demoPhone = '90 123 45 67';
  static const demoPin = '1234';

  static String _cleanUrl(String url) {
    var u = url.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  final TokenStorage tokens;

  String _baseUrl;
  String get baseUrl => _baseUrl;
  set baseUrl(String url) => _baseUrl = _cleanUrl(url);

  Duration timeout;

  /// false — faqat dizayn ko'rinishi (test/preview): serverga so'rov yuborilmaydi.
  final bool isRemoteEnabled;

  String? get token => tokens.accessToken;

  bool get isAuthenticated => tokens.hasSession;

  /// Saqlangan tokenlarni yuklaydi (ilova ochilganda bir marta).
  Future<void> init() => tokens.load();

  /// Tizimdan chiqishda tokenlarni o'chiradi.
  Future<void> clearAuth() => tokens.clear();
}

import '../network/json_parsers.dart';

/// Ilova haqida (pubspec.yaml dagi `version` bilan bir xil saqlang).
abstract final class AppInfo {
  static const String version = '1.0.0';

  /// Veb-sayt: hisobot, mijozlar, nasiya va avvalgi mashinalar shu yerda.
  /// Manzil `env/prod.json` dagi `WEB_URL` dan olinadi (domen o'zgarsa — faqat shu fayl).
  static const String webUrl = String.fromEnvironment(
    'WEB_URL',
    defaultValue: 'https://avtosavdo.uz/',
  );

  /// Saytdagi shartnoma sahifasi (`/clients/<sotuv UUID>`).
  /// Server ID si noma'lum bo'lsa — bosh sahifa.
  static String saleUrl(int saleId) {
    final uuid = IdRegistry.toUuid(saleId);
    if (!uuid.contains('-')) return webUrl;
    final base = webUrl.endsWith('/') ? webUrl : '$webUrl/';
    return '${base}clients/${Uri.encodeComponent(uuid)}';
  }
}

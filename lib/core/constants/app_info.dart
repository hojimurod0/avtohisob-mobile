import '../network/json_parsers.dart';

/// Ilova haqida (pubspec.yaml dagi `version` bilan bir xil saqlang).
abstract final class AppInfo {
  static const String version = '1.0.0';

  /// Veb-sayt: hisobot, mijozlar, nasiya va avvalgi mashinalar shu yerda.
  /// Manzil `env/prod.json` dagi `WEB_URL` dan olinadi (domen o'zgarsa — faqat shu fayl).
  /// Berilmagan bo'lsa bo'sh — "Saytda ko'rish" tugmalari "sayt manzili sozlanmagan" deydi.
  static const String webUrl = String.fromEnvironment('WEB_URL');

  /// Saytdagi shartnoma sahifasi (`/clients/<sotuv UUID>`).
  /// Server ID si noma'lum bo'lsa — bosh sahifa.
  static String saleUrl(int saleId, {String site = webUrl}) {
    final uuid = IdRegistry.toUuid(saleId);
    if (site.isEmpty || !uuid.contains('-')) return site;
    final base = site.endsWith('/') ? site : '$site/';
    return '${base}clients/${Uri.encodeComponent(uuid)}';
  }
}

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

  /// Mijozga ochiq qarz sahifasi: `<WEB_URL>/q/<token>`. Sayt manzili sozlanmagan yoki token yo'q — bo'sh.
  static String publicDebtUrl(String token, {String site = webUrl}) {
    if (site.isEmpty || token.isEmpty) return '';
    final base = site.endsWith('/') ? site.substring(0, site.length - 1) : site;
    return '$base/q/${Uri.encodeComponent(token)}';
  }
}

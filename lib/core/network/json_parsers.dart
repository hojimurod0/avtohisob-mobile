// JSON maydonlarini xavfsiz o'qish: server pulni son yoki satr ("310000000") ko'rinishida,
// sanani "2026-10-17" yoki "2026-10-17T00:00:00.000Z" ko'rinishida yuborishi mumkin.
// json_serializable modellarida `@JsonKey(fromJson: ...)` orqali ishlatiladi.

/// Backenddagi UUID (satr) va ilovadagi butun son (int) identifikatorlar o'rtasidagi
/// ikki tomonlama xarita (mapping).
///
/// Raqam UUID dan hisoblanadi (xesh), shuning uchun ilova qayta ochilganda ham bir UUID
/// doim bir xil raqam oladi: telefonda shu raqam bilan saqlangan ma'lumot (pasport rasmi,
/// izoh) boshqa yozuvga o'tib qolmaydi.
abstract final class IdRegistry {
  static final Map<String, int> _uuidToInt = {};
  static final Map<int, String> _intToUuid = {};

  /// Xesh shu oraliqda: serverdagi oddiy raqamli ID lar bilan to'qnashmaydi.
  static const _offset = 1000000000;

  /// 2^47 dan kichik tub son: `h * 31` 2^53 dan oshmaydi — webda (JS) ham aniq hisoblanadi.
  static const _modulus = 140737488355213;

  static int stableHash(String uuid) {
    var h = 0;
    for (final unit in uuid.codeUnits) {
      h = (h * 31 + unit) % _modulus;
    }
    return _offset + h;
  }

  static int toInt(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    final parsed = int.tryParse(trimmed);
    if (parsed != null) {
      _intToUuid[parsed] = trimmed;
      _uuidToInt[trimmed] = parsed;
      return parsed;
    }
    return _uuidToInt.putIfAbsent(trimmed, () {
      var id = stableHash(trimmed);
      // To'qnashuv (amalda deyarli bo'lmaydi) — keyingi bo'sh raqam.
      while (_intToUuid.containsKey(id) && _intToUuid[id] != trimmed) {
        id++;
      }
      _intToUuid[id] = trimmed;
      return id;
    });
  }

  static String toUuid(int? id) {
    if (id == null || id <= 0) return '';
    return _intToUuid[id] ?? id.toString();
  }

  static void clear() {
    _uuidToInt.clear();
    _intToUuid.clear();
  }
}

int intFrom(Object? v) {
  if (v == null) return 0;
  if (v is num) return v.toInt();
  final s = v.toString().trim();
  final n = num.tryParse(s);
  if (n != null) return n.toInt();
  return IdRegistry.toInt(s);
}

int? intOrNull(Object? v) {
  if (v == null) return null;
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  if (v is num) return v.toInt();
  final n = num.tryParse(s);
  if (n != null) return n.toInt();
  final id = IdRegistry.toInt(s);
  return id == 0 ? null : id;
}

String strFrom(Object? v) => v?.toString() ?? '';

bool boolFrom(Object? v) => v == true || v == 1 || v?.toString().toLowerCase() == 'true';

/// Kun sanasi (vaqtsiz, mahalliy). "2026-10-17" → 2026-10-17 00:00.
/// UTC yarim tunidagi vaqt belgisi ham shu kunga tushadi (vaqt zonasi siljimaydi).
DateTime? dateOrNull(Object? v) {
  if (v == null) return null;
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  if (s.length <= 10) {
    final parts = s.split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null) return DateTime(y, m, d);
    }
    return null;
  }
  final parsed = DateTime.tryParse(s);
  if (parsed == null) return null;
  if (parsed.isUtc && parsed.hour == 0 && parsed.minute == 0 && parsed.second == 0) {
    return DateTime(parsed.year, parsed.month, parsed.day);
  }
  final local = parsed.toLocal();
  return DateTime(local.year, local.month, local.day);
}

DateTime dateFrom(Object? v) => dateOrNull(v) ?? _today();

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// Backendga yuboriladigan kun: "2026-10-17".
String apiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String? apiDateOrNull(DateTime? d) => d == null ? null : apiDate(d);

/// "+998 90 123 45 67" → "+998901234567"; to'liq bo'lmasa null.
String? apiPhone(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('998')) digits = digits.substring(3);
  return digits.length == 9 ? '+998$digits' : null;
}

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/json_parsers.dart';

/// Server rejimida pasport rasmlarining telefondagi nusxasi: sotuv id → oldi va orqa tomoni fayl yo'li.
///
/// Rasm serverga yuklanadi, lekin server hali qabul qilmasa (eski backend) yoki internet bo'lmasa ham
/// shu telefonda mijoz kartasida ko'rinib turadi. Serverga yuklangani belgilanadi — yuklanmaganlari
/// keyingi safar (masalan, backend yangilangach) qayta yuboriladi.
class PassportPhotoStore {
  /// v1/v2 yozuvlari ilova ichidagi vaqtinchalik raqam bilan saqlangan edi — ilova qayta ochilganda
  /// u raqam boshqa shartnomaga tegishli bo'lib qolardi. Ular o'qilmaydi (begona pasport ko'rinmasin
  /// va serverga boshqa shartnomaga yuklanmasin); rasm fayllari telefonda qoladi.
  static const _key = 'passport_photos_v3';
  static const _staleKeys = ['passport_photos_v1', 'passport_photos_v2'];

  /// Kalit — sotuvning server UUID si: `uuid` — oldi tomoni, `uuid:back` — orqa tomoni, `uuid:up`, `uuid:back:up` — serverga yuklangan.
  Map<String, String>? _cache;

  static String _k(int saleId, bool back) {
    final id = IdRegistry.toUuid(saleId);
    return back ? '$id:back' : id;
  }

  Future<Map<String, String>> _load() async {
    if (_cache != null) return _cache!;
    final map = <String, String>{};
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in _staleKeys) {
        if (prefs.containsKey(key)) await prefs.remove(key);
      }
      final raw = prefs.getString(_key);
      if (raw != null) {
        (jsonDecode(raw) as Map).forEach((k, v) {
          if (v is String && v.isNotEmpty) map['$k'] = v;
        });
      }
    } catch (_) {
      // Xotira o'qilmasa yoki yozuv buzilgan bo'lsa — rasmlar serverdagi manzildan ko'rsatiladi.
    }
    return _cache = map;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(_cache));
    } catch (_) {
      // Yozilmasa ham shu seansda xotirada qoladi; sotuv to'xtamasligi kerak.
    }
  }

  /// Sotuvning telefondagi rasmlari: (oldi, orqasi), bo'lmasa bo'sh satr.
  Future<({String front, String back})> pathsFor(int saleId) async {
    final map = await _load();
    return (front: map[_k(saleId, false)] ?? '', back: map[_k(saleId, true)] ?? '');
  }

  /// Hamma sotuvlar uchun (ro'yxatni bir marta to'ldirish).
  Future<Map<String, String>> all() async => Map.unmodifiable(await _load());

  static String frontOf(Map<String, String> all, int saleId) => all[_k(saleId, false)] ?? '';

  static String backOf(Map<String, String> all, int saleId) => all[_k(saleId, true)] ?? '';

  Future<void> save(int saleId, String path, {bool back = false}) async {
    final map = await _load();
    map[_k(saleId, back)] = path;
    map.remove('${_k(saleId, back)}:up');
    await _persist();
  }

  Future<bool> isUploaded(int saleId, {bool back = false}) async => (await _load()).containsKey('${_k(saleId, back)}:up');

  Future<void> markUploaded(int saleId, {bool back = false}) async {
    (await _load())['${_k(saleId, back)}:up'] = '1';
    await _persist();
  }
}

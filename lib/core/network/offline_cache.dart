import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Internetsiz rejim: oxirgi yuklangan ro'yxatlar (mashinalar, sotuvlar, to'lovlar) telefonda saqlanadi.
/// Server javob bermasa — shu nusxa ko'rsatiladi va tepada "Internet yo'q" yozuvi chiqadi.
/// Fayl ilovaning shaxsiy papkasida; tizimdan chiqishda o'chiriladi.
abstract final class OfflineCache {
  /// Server bilan aloqa yo'q va ma'lumot nusxadan ko'rsatilyapti: nusxa saqlangan vaqt. Aloqa bor bo'lsa null.
  static final ValueNotifier<DateTime?> offlineSince = ValueNotifier<DateTime?>(null);

  static Future<File?> _file() async {
    if (kIsWeb) return null;
    try {
      final dir = await getApplicationSupportDirectory();
      return File('${dir.path}${Platform.pathSeparator}offline_cache.json');
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic>? _memory;

  static Future<Map<String, dynamic>> _read() async {
    if (_memory != null) return _memory!;
    final file = await _file();
    try {
      if (file != null && await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map<String, dynamic>) return _memory = decoded;
      }
    } catch (_) {}
    return _memory = <String, dynamic>{};
  }

  static Timer? _flushTimer;

  /// Faylga yozish bir necha so'rovdan keyin bir marta bajariladi (har bir javobda butun faylni qayta yozmaslik uchun).
  static void _scheduleFlush() {
    _flushTimer?.cancel();
    _flushTimer = Timer(const Duration(seconds: 1), () async {
      try {
        final file = await _file();
        await file?.writeAsString(jsonEncode(await _read()), flush: true);
      } catch (e) {
        debugPrint('Offline nusxa yozilmadi: $e');
      }
    });
  }

  /// Muvaffaqiyatli javobni saqlaydi va "internet bor" holatiga qaytaradi.
  static Future<void> save(String key, List<Map<String, dynamic>> items) async {
    offlineSince.value = null;
    (await _read())[key] = {'at': DateTime.now().toIso8601String(), 'items': items};
    _scheduleFlush();
  }

  /// Ixtiyoriy javobni (ro'yxat yoki obyekt) saqlaydi: xarajatlar, sozlamalar, to'lovlar va h.k.
  static Future<void> saveRaw(String key, Object? data) async {
    offlineSince.value = null;
    (await _read())[key] = {'at': DateTime.now().toIso8601String(), 'raw': data};
    _scheduleFlush();
  }

  /// [saveRaw] bilan saqlangan javob (bo'lmasa null). Topilsa — "internet yo'q" holati yoqiladi.
  static Future<Object?> loadRaw(String key) async {
    final entry = (await _read())[key];
    if (entry is! Map || !entry.containsKey('raw')) return null;
    final at = DateTime.tryParse('${entry['at']}');
    final current = offlineSince.value;
    if (at != null && (current == null || at.isBefore(current))) offlineSince.value = at;
    return entry['raw'];
  }

  /// Saqlangan nusxa (bo'lmasa null). Topilsa — "internet yo'q" holati yoqiladi.
  static Future<List<Map<String, dynamic>>?> load(String key) async {
    final entry = (await _read())[key];
    if (entry is! Map) return null;
    final items = entry['items'];
    if (items is! List) return null;
    final at = DateTime.tryParse('${entry['at']}');
    final current = offlineSince.value;
    if (at != null && (current == null || at.isBefore(current))) offlineSince.value = at;
    return items.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// Tizimdan chiqishda: boshqa foydalanuvchi oldingi ma'lumotni ko'rmasin.
  static Future<void> clear() async {
    _flushTimer?.cancel();
    _memory = <String, dynamic>{};
    offlineSince.value = null;
    try {
      final file = await _file();
      if (file != null && await file.exists()) await file.delete();
    } catch (_) {}
  }
}

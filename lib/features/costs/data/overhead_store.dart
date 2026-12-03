import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/overhead.dart';
import 'models/overhead_dto.dart';

/// Umumiy xarajatlar telefonda saqlanadi: internetsiz ham yo'qolmaydi.
abstract final class OverheadStore {
  static const _key = 'costs.overheads';

  static Future<List<Overhead>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return const [];
      return [
        for (final e in jsonDecode(raw) as List)
          OverheadDto.fromJson(e as Map<String, dynamic>),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> save(List<Overhead> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode([for (final o in items) OverheadDto.toJson(o)]),
      );
    } catch (_) {}
  }
}

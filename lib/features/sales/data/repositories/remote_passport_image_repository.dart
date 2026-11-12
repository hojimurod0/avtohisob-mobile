import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_config.dart';
import '../../domain/repositories/passport_image_repository.dart';

/// Pasport rasmlarini ilovaning API mijozi orqali oladi: token muddati tugagan bo'lsa u yangilanadi va so'rov
/// qaytariladi. Bir nechta rasm xotirada saqlanadi (pasport rasmi ~200–500 KB).
class RemotePassportImageRepository implements PassportImageRepository {
  RemotePassportImageRepository({required ApiClient client, required ApiConfig config}) : _client = client, _config = config;

  final ApiClient _client;
  final ApiConfig _config;

  final Map<String, Uint8List> _cache = {};
  final _changes = StreamController<void>.broadcast();
  static const _cacheSize = 24;

  /// Har [clear] dan keyin oshadi: server `Cache-Control: no-cache` beradi, versiya qo'shilsa
  /// oraliq keshlar ham eski rasmni bermaydi.
  int _version = 0;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  int get version => _version;

  /// Server manzili: to'liq URL, API ichidagi yo'l (`/sales/…/passport-photo`) yoki fayl yo'li (`/uploads/…`).
  @visibleForTesting
  static String? serverUrl(String path, String baseUrl) {
    if (path.startsWith('http')) return path;
    if (!path.startsWith('/')) return null;
    // Telefon fayli bo'lib, o'chib ketgan bo'lsa (masalan /data/user/...), serverdan so'ralmaydi.
    if (path.startsWith('/data/') || path.startsWith('/storage/') || path.startsWith('/var/')) return null;
    final api = Uri.parse(baseUrl);
    if (path.startsWith('/uploads') || path.startsWith('/api/')) return api.replace(path: path).toString();
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    return '$base$path';
  }

  @override
  Future<Uint8List?> load(String path) async {
    final url = serverUrl(path, _config.baseUrl);
    if (url == null) return null;
    final cached = _cache[url];
    if (cached != null) return cached;
    try {
      final response = await _client.dio.get<List<int>>(
        url,
        queryParameters: {'v': _version},
        options: Options(responseType: ResponseType.bytes),
      );
      final data = response.data;
      if (data == null || data.isEmpty) return null;
      final bytes = Uint8List.fromList(data);
      if (_cache.length >= _cacheSize) _cache.remove(_cache.keys.first);
      _cache[url] = bytes;
      return bytes;
    } on DioException {
      // 404 (rasm yo'q), internet yo'q yoki token yangilanmadi — "Rasm yo'q" belgisi.
      return null;
    }
  }

  @override
  void clear() {
    _cache.clear();
    _version++;
    _changes.add(null);
  }
}

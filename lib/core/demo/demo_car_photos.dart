import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Demo rejimdagi mashina rasmlari (`/cars/:id/photos…`): faqat xotirada, haqiqiy server bilan bir xil javoblar.
class DemoCarPhotos {
  DemoCarPhotos({required this.newId, required this.ok, required this.fail, required this.carExists});

  final String Function() newId;
  final ResponseBody Function(Object? data, [int status]) ok;
  final ResponseBody Function(int status, String message, {String? code}) fail;
  final bool Function(String carId) carExists;

  static const limit = 8;
  static final _list = RegExp(r'^/cars/([^/]+)/photos$');
  static final _one = RegExp(r'^/cars/([^/]+)/photos/([^/]+)$');

  final _photos = <Map<String, dynamic>>[];
  final _files = <String, Uint8List>{};

  bool handles(String path) => _list.hasMatch(path) || _one.hasMatch(path);

  /// `GET /cars` dagi kabi: asosiy rasm va rasmlar soni.
  Map<String, dynamic> cover(String carId) {
    final mine = _of(carId);
    return {'cover_photo_id': mine.isEmpty ? null : mine.first['id'], 'photo_count': mine.length};
  }

  /// Mashina o'chirilganda.
  void removeCar(String carId) {
    for (final p in _of(carId)) {
      _files.remove(p['id']);
    }
    _photos.removeWhere((p) => p['car_id'] == carId);
  }

  List<Map<String, dynamic>> _of(String carId) =>
      _photos.where((p) => p['car_id'] == carId).toList()..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));

  Map<String, dynamic> _json(Map<String, dynamic> p) => {...p, 'url': '/api/v1/cars/${p['car_id']}/photos/${p['id']}'};

  Future<ResponseBody> handle(String method, String path, Object? data) async {
    final list = _list.firstMatch(path);
    final carId = (list ?? _one.firstMatch(path))!.group(1)!;
    if (!carExists(carId)) return fail(404, 'Mashina topilmadi', code: 'CAR_NOT_FOUND');
    if (list != null) {
      if (method == 'POST') return _add(carId, data);
      return ok(_of(carId).map(_json).toList());
    }
    final photoId = _one.firstMatch(path)!.group(2)!;
    final photo = _of(carId).where((p) => p['id'] == photoId).firstOrNull;
    if (photo == null) return fail(404, 'Rasm topilmadi', code: 'CAR_PHOTO_NOT_FOUND');
    if (method == 'DELETE') {
      _photos.remove(photo);
      _files.remove(photoId);
      return ok({'deleted': true});
    }
    return ResponseBody.fromBytes(
      _files[photoId] ?? Uint8List(0),
      200,
      headers: {
        Headers.contentTypeHeader: ['image/jpeg'],
      },
    );
  }

  Future<ResponseBody> _add(String carId, Object? data) async {
    final file = data is FormData ? data.files.where((f) => f.key == 'photo').firstOrNull?.value : null;
    if (file == null) return fail(400, 'Rasm fayli yuborilmadi', code: 'FILE_REQUIRED');
    final mine = _of(carId);
    if (mine.length >= limit) return fail(422, "Bitta mashinaga eng ko'pi bilan $limit ta rasm", code: 'CAR_PHOTO_LIMIT');
    // Dio so'rovni yuborishda faylni o'qib bo'lgan — nusxasidan o'qiladi.
    final bytes = await file.clone().finalize().fold<List<int>>(<int>[], (all, chunk) => all..addAll(chunk));
    final photo = <String, dynamic>{
      'id': newId(),
      'car_id': carId,
      'position': mine.fold<int>(0, (m, p) => (p['position'] as int) + 1 > m ? (p['position'] as int) + 1 : m),
      'created_at': DateTime.now().toUtc().toIso8601String(),
    };
    _photos.add(photo);
    _files[photo['id'] as String] = Uint8List.fromList(bytes);
    return ok(_json(photo), 201);
  }
}

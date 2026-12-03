import 'dart:typed_data';

import '../../../../core/events/data_changes.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/api_guard.dart';
import '../../../sales/domain/repositories/photo_repository.dart';
import '../../domain/entities/car_photo.dart';
import '../../domain/repositories/car_photo_repository.dart';
import '../datasources/car_photos_remote_data_source.dart';
import '../legacy_car_photo_store.dart';

/// Mashina rasmlari — backend API orqali. Rasm baytlari xotirada saqlanadi (bir rasm ~200–500 KB).
class RemoteCarPhotoRepository implements CarPhotoRepository {
  RemoteCarPhotoRepository({required CarPhotosRemoteDataSource remote, required DataChanges changes, required PhotoRepository device})
    : _remote = remote,
      _changes = changes,
      _device = device;

  final CarPhotosRemoteDataSource _remote;
  final DataChanges _changes;

  /// Telefondagi eski fayllarni ko'chirgandan keyin o'chirish uchun.
  final PhotoRepository _device;

  static const _cacheSize = 24;
  final Map<String, Uint8List> _cache = {};

  /// Bir rasm bir vaqtda ikki joyda (karta va sahifa) so'ralsa — bitta so'rov.
  final Map<String, Future<Uint8List?>> _loading = {};

  /// Shu ishga tushishda ko'chirishga urinilgan mashinalar.
  final Set<int> _moveTried = {};

  @override
  Future<List<CarPhoto>> getPhotos(int carId) => guardApi(() async {
    final list = (await _remote.getPhotos(carId)).map((d) => d.toEntity()).toList();
    return list..sort((a, b) => a.position.compareTo(b.position));
  });

  @override
  Future<CarPhoto> addPhoto(int carId, String filePath) => guardApi(() async {
    final photo = (await _remote.addPhoto(carId, filePath)).toEntity();
    // Shu mashina qayta o'qiladi: kartadagi kichik rasm (`cover_photo_id`) yangilanadi.
    _changes.notify(DataChange.car(carId));
    return photo;
  });

  @override
  Future<void> deletePhoto(int carId, String photoId) => guardApi(() async {
    await _remote.deletePhoto(carId, photoId);
    _cache.remove(photoId);
    _changes.notify(DataChange.car(carId));
  });

  @override
  Future<Uint8List?> loadImage(int carId, String photoId) {
    final cached = _cache[photoId];
    if (cached != null) return Future.value(cached);
    // Blok tanasi: `remove` qaytargan Future'ni `whenComplete` kutib qolmasin (o'zini o'zi kutadi).
    return _loading[photoId] ??= _fetch(carId, photoId).whenComplete(() {
      _loading.remove(photoId);
    });
  }

  Future<Uint8List?> _fetch(int carId, String photoId) async {
    try {
      final bytes = await _remote.getImage(carId, photoId);
      if (bytes.isEmpty) return null;
      if (_cache.length >= _cacheSize) _cache.remove(_cache.keys.first);
      _cache[photoId] = bytes;
      return bytes;
    } catch (_) {
      // 404, internet yo'q yoki token yangilanmadi — UI "rasm yo'q" belgisini ko'rsatadi.
      return null;
    }
  }

  @override
  Future<int> moveLocalPhotos(int carId) async {
    if (!_moveTried.add(carId)) return 0;
    final paths = await LegacyCarPhotoStore.list(carId);
    if (paths.isEmpty) return 0;
    var moved = 0;
    final left = <String>[];
    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      try {
        await _remote.addPhoto(carId, path);
        moved++;
        await _device.delete(path);
      } on ApiException catch (e) {
        if (_rejected(e)) {
          // Server rad etdi (chegara 8 ta, fayl noto'g'ri, mashina yo'q) — qayta urinishdan foyda yo'q.
          await _device.delete(path);
          continue;
        }
        // Internet yo'q yoki server vaqtincha javob bermadi: qolganlari sahifa keyingi ochilganda ko'chiriladi.
        left.addAll(paths.skip(i));
        _moveTried.remove(carId);
        break;
      } catch (_) {
        // Fayl telefonda yo'q (o'chib ketgan) — ro'yxatdan chiqariladi.
      }
    }
    await LegacyCarPhotoStore.save(carId, left);
    if (moved > 0) _changes.notify(DataChange.car(carId));
    return moved;
  }

  static bool _rejected(ApiException e) =>
      e is ValidationException || e is NotFoundException || e is ForbiddenException || e is ConflictException;
}

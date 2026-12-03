import 'dart:typed_data';

import '../../../../core/error/app_failure.dart';
import '../../../sales/domain/repositories/photo_repository.dart';
import '../entities/car_photo.dart';
import '../repositories/car_photo_repository.dart';

class GetCarPhotos {
  const GetCarPhotos(this._photos);

  final CarPhotoRepository _photos;

  Future<List<CarPhoto>> call(int carId) => _photos.getPhotos(carId);
}

/// Kamera yoki galereyadan rasm olib, serverga yuklaydi. Foydalanuvchi bekor qilsa — `null`.
class AddCarPhoto {
  const AddCarPhoto(this._photos, this._device);

  final CarPhotoRepository _photos;
  final PhotoRepository _device;

  Future<CarPhoto?> call({required int carId, required PhotoSource source, required int currentCount}) async {
    if (currentCount >= CarPhotoRepository.maxPhotos) {
      throw const AppFailure('Bitta mashinaga eng ko‘pi bilan ${CarPhotoRepository.maxPhotos} ta rasm');
    }
    final path = await _device.pick(source);
    if (path == null) return null;
    try {
      return await _photos.addPhoto(carId, path);
    } finally {
      // Serverda saqlandi (yoki yuklanmadi — qayta olinadi): telefondagi nusxa kerak emas.
      await _device.delete(path);
    }
  }
}

class DeleteCarPhoto {
  const DeleteCarPhoto(this._photos);

  final CarPhotoRepository _photos;

  Future<void> call({required int carId, required String photoId}) => _photos.deletePhoto(carId, photoId);
}

class LoadCarPhotoImage {
  const LoadCarPhotoImage(this._photos);

  final CarPhotoRepository _photos;

  Future<Uint8List?> call({required int carId, required String photoId}) => _photos.loadImage(carId, photoId);
}

/// Mashina sahifasi ochilganda: telefonda qolgan eski rasmlarni serverga ko'chiradi.
class MoveLocalCarPhotos {
  const MoveLocalCarPhotos(this._photos);

  final CarPhotoRepository _photos;

  Future<int> call(int carId) => _photos.moveLocalPhotos(carId);
}

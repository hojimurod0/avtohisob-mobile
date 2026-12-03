import 'dart:typed_data';

import '../entities/car_photo.dart';

/// Mashina rasmlari (serverda). Rasm qo'shilsa yoki o'chirilsa mashinalar ro'yxati yangilanadi
/// (kartadagi kichik rasm `cover_photo_id` dan olinadi).
abstract interface class CarPhotoRepository {
  /// Bitta mashinaga eng ko'pi bilan shuncha rasm (server chegarasi).
  static const maxPhotos = 8;

  /// Tartib bo'yicha (birinchisi — asosiy rasm).
  Future<List<CarPhoto>> getPhotos(int carId);

  /// [filePath] — telefondagi fayl. Serverda saqlangan rasm qaytadi.
  Future<CarPhoto> addPhoto(int carId, String filePath);

  Future<void> deletePhoto(int carId, String photoId);

  /// Rasm baytlari. Rasm yo'q, internet yo'q yoki o'qib bo'lmasa — `null`.
  Future<Uint8List?> loadImage(int carId, String photoId);

  /// Oldin faqat shu telefonda saqlangan rasmlarni serverga ko'chiradi (har mashina uchun bir marta).
  /// Ko'chirilgan rasmlar soni qaytadi.
  Future<int> moveLocalPhotos(int carId);
}

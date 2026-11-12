import '../../../../core/utils/photo_source.dart';

export '../../../../core/utils/photo_source.dart';

/// Mashina va pasport rasmlarini saqlash.
abstract interface class PhotoRepository {
  /// Rasmni oladi va saqlaydi. Foydalanuvchi bekor qilsa null.
  Future<String?> pick(PhotoSource source);

  Future<void> delete(String path);
}

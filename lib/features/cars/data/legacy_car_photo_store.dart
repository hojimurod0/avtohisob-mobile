import 'package:shared_preferences/shared_preferences.dart';

/// Rasmlar serverga ulanishidan oldin faqat shu telefonda saqlangan ro'yxat (mashina → fayl yo'llari).
/// Faqat o'qiladi va serverga ko'chirilgandan keyin tozalanadi; yangi rasm bu yerga yozilmaydi.
abstract final class LegacyCarPhotoStore {
  static String _key(int carId) => 'car_photos.$carId';

  static Future<List<String>> list(int carId) async {
    try {
      return (await SharedPreferences.getInstance()).getStringList(_key(carId)) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  /// Ko'chirilmay qolganlarini saqlaydi; ro'yxat bo'sh bo'lsa kalit o'chiriladi.
  static Future<void> save(int carId, List<String> paths) async {
    final prefs = await SharedPreferences.getInstance();
    if (paths.isEmpty) {
      await prefs.remove(_key(carId));
    } else {
      await prefs.setStringList(_key(carId), paths);
    }
  }
}

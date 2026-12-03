import '../../../../core/events/data_changes.dart';
import '../entities/car.dart';

/// Mashinalar ombori manbai.
///
/// Hozir SQLite ([LocalInventoryRepository]) ishlatiladi. Backend'ga o'tishda
/// shu interfeysni API orqali amalga oshiruvchi klass yoziladi va
/// `core/di/injection.dart` da almashtiriladi, qolgan kod o'zgarmaydi.
abstract interface class InventoryRepository {
  /// Ma'lumot o'zgarganda signal beradi (BLoC'lar qayta yuklaydi).
  /// Nima o'zgargani bilan (faqat ta'sirlangan mashina qayta o'qiladi).
  Stream<DataChange> get changes;

  Future<List<Car>> getCars();

  Future<Car?> getCar(int id);

  /// Bitta mashinani serverdan qayta o'qiydi (yozuvdan keyin). Mashina yo'q (o'chirilgan) — null;
  /// o'qib bo'lmasa — xato (ro'yxat to'liq qayta yuklanadi).
  Future<Car?> reloadCar(int id);

  Future<int> addCar(Car car);

  /// Faqat omborda turgan mashina yangilanadi, aks holda [AppFailure].
  Future<void> updateCar(Car car);

  /// Faqat omborda turgan mashina o'chiriladi, aks holda [AppFailure].
  Future<void> deleteCar(int id);

  /// Kimdan olingani pasporti: ID-karta raqami va JShShIR (bo'sh satr — o'chirish). Sotilgan mashinada ham.
  Future<void> updateSellerPassportIds({required int carId, required String number, required String pinfl});

  /// Kimdan olingani pasport rasmini serverga yuklaydi (qo'shish yoki almashtirish). Yuklanmasa — [AppFailure].
  Future<void> setSellerPassportPhoto({required int carId, required String path, bool back = false});

  /// [addCar] / [updateCar] da pasport rasmi serverga yetib bormadi (mashina baribir saqlangan).
  bool sellerPhotosPending(int carId);
}

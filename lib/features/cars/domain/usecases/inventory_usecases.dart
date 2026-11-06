import '../../../../core/error/app_failure.dart';
import '../../../sales/domain/logic/passport_validation.dart';
import '../../../sales/domain/repositories/photo_repository.dart';
import '../entities/car.dart';
import '../logic/car_validation.dart';
import '../repositories/inventory_repository.dart';

/// Yangi mashina qo'shadi yoki mavjudini yangilaydi.
class SaveCar {
  const SaveCar(this._inventory);

  final InventoryRepository _inventory;

  /// false — mashina saqlandi, lekin pasport rasmi serverga yuklanmadi (mashina sahifasidan qayta yuklanadi).
  Future<bool> call(Car car) async => (await save(car)).photosOk;

  /// [call] bilan bir xil, lekin saqlangan mashina ID si ham qaytadi (yangi mashinaga olingan narxini yozish uchun).
  Future<({int id, bool photosOk})> save(Car car) async {
    final cars = await _inventory.getCars();
    final errors = validateCar(car, others: cars);
    if (errors.isNotEmpty) throw CarValidationFailure(errors);
    final passportError = validateDocNumber(car.sellerPassportNumber.trim().toUpperCase()) ?? validatePinfl(car.sellerPassportPinfl.trim());
    if (passportError != null) throw AppFailure(passportError);
    final int id;
    if (car.id == null) {
      id = await _inventory.addCar(car);
    } else {
      await _inventory.updateCar(car);
      id = car.id!;
    }
    return (id: id, photosOk: !_inventory.sellerPhotosPending(id));
  }
}

class DeleteCar {
  const DeleteCar(this._inventory);

  final InventoryRepository _inventory;

  Future<void> call(int carId) async {
    final car = await _inventory.getCar(carId);
    if (car != null && !car.inStock) throw const AppFailure('Sotilgan mashinani o‘chirib bo‘lmaydi');
    await _inventory.deleteCar(carId);
  }
}

/// Mashina sahifasida kimdan olingani pasport raqami va JShShIR ni tahrirlash (sotilgan mashinada ham).
class UpdateSellerPassportIds {
  const UpdateSellerPassportIds(this._inventory);

  final InventoryRepository _inventory;

  Future<void> call({required int carId, required String number, required String pinfl}) async {
    final n = number.replaceAll(RegExp(r'\s'), '').toUpperCase();
    final p = pinfl.trim();
    final error = validateDocNumber(n) ?? validatePinfl(p);
    if (error != null) throw AppFailure(error);
    await _inventory.updateSellerPassportIds(carId: carId, number: n, pinfl: p);
  }
}

/// Kimdan olingani pasport rasmini olib serverga yuklaydi (qo'shish yoki almashtirish).
class AttachSellerPassportPhoto {
  const AttachSellerPassportPhoto(this._inventory, this._photos);

  final InventoryRepository _inventory;
  final PhotoRepository _photos;

  /// Foydalanuvchi rasm olmasa false. [back] — orqa tomoni.
  Future<bool> call({required int carId, required PhotoSource source, bool back = false}) async {
    final path = await _photos.pick(source);
    if (path == null) return false;
    try {
      await _inventory.setSellerPassportPhoto(carId: carId, path: path, back: back);
    } finally {
      // Serverda saqlandi (yoki yuklanmadi — qayta olinadi): telefondagi nusxa kerak emas.
      await _photos.delete(path);
    }
    return true;
  }
}

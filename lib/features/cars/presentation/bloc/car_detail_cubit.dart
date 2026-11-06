import '../../../../core/error/app_failure.dart';
import '../../../sales/domain/repositories/photo_repository.dart';
import '../../domain/usecases/inventory_usecases.dart';
import '../../../../core/bloc/action_cubit.dart';
import '../../../sales/presentation/widgets/passport_photo.dart' show PassportImage;

/// Mashina sahifasidagi amallar: o'chirish, kimdan olingani pasportini tahrirlash va rasmini yuklash.
class CarDetailCubit extends ActionCubit {
  CarDetailCubit({
    required this.carId,
    required DeleteCar deleteCar,
    UpdateSellerPassportIds? updateSellerIds,
    AttachSellerPassportPhoto? attachSellerPhoto,
  }) : _deleteCar = deleteCar,
       _updateSellerIds = updateSellerIds,
       _attachSellerPhoto = attachSellerPhoto;

  final int carId;
  final DeleteCar _deleteCar;
  final UpdateSellerPassportIds? _updateSellerIds;
  final AttachSellerPassportPhoto? _attachSellerPhoto;

  /// Muvaffaqiyatli o'chirilganda natija sifatida shu belgi qaytadi (ekran yopiladi).
  static const deleted = 'deleted';

  Future<void> deleteCar() => run(() async {
    await _deleteCar(carId);
    return deleted;
  }, success: 'Mashina o‘chirildi');

  Future<bool> updateSellerIds({required String number, required String pinfl}) => run(
    () => _updateSellerIds!(carId: carId, number: number, pinfl: pinfl),
    success: 'Pasport ma’lumotlari saqlandi',
  );

  Future<void> attachSellerPhoto(PhotoSource source, {bool back = false}) => run(() async {
    final saved = await _attachSellerPhoto!(carId: carId, source: source, back: back);
    // Bo'sh xabar: foydalanuvchi rasm olmadi — hech narsa ko'rsatilmaydi.
    if (!saved) throw const AppFailure('');
    PassportImage.refresh();
    return null;
  }, success: 'Pasport rasmi yuklandi');
}

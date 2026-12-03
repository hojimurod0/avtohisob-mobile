import '../../../../core/bloc/action_cubit.dart';
import '../../../../core/error/app_failure.dart';
import '../../domain/entities/payment.dart';
import '../../domain/repositories/passport_image_repository.dart';
import '../../domain/repositories/photo_repository.dart';
import '../../domain/usecases/sales_usecases.dart';

class ContractCubit extends ActionCubit {
  ContractCubit({
    required this.saleId,
    required DeletePayment deletePayment,
    required CancelSale cancelSale,
    required VoidPayment voidPayment,
    required AttachPassportPhoto attachPassport,
    required UpdatePassportIds updatePassportIds,
    PassportImageRepository? passportImages,
  }) : _updatePassportIds = updatePassportIds,
       _deletePayment = deletePayment,
       _cancelSale = cancelSale,
       _voidPayment = voidPayment,
       _attachPassport = attachPassport,
       _passportImages = passportImages;

  final int saleId;
  final DeletePayment _deletePayment;
  final CancelSale _cancelSale;
  final VoidPayment _voidPayment;
  final AttachPassportPhoto _attachPassport;
  final UpdatePassportIds _updatePassportIds;
  final PassportImageRepository? _passportImages;

  Future<bool> updatePassportIds({required String number, required String pinfl}) => run(
    () => _updatePassportIds(saleId: saleId, number: number, pinfl: pinfl),
    success: 'Pasport ma‘lumotlari saqlandi',
  );

  static const cancelled = 'cancelled';

  Future<void> deletePayment(Payment payment) => run(() => _deletePayment(payment), success: 'To‘lov bekor qilindi');

  Future<void> voidPayment(Payment payment, {required String reason, String voidedBy = 'Diller'}) => run(
    () => _voidPayment(payment: payment, reason: reason, voidedBy: voidedBy),
    success: 'To‘lov bekor qilindi',
  );

  Future<void> attachPassport(PhotoSource source, {bool back = false}) => run(() async {
    final saved = await _attachPassport(saleId: saleId, source: source, back: back);
    // Bo'sh xabar: foydalanuvchi rasm olmadi — hech narsa ko'rsatilmaydi.
    if (!saved) throw const AppFailure('');
    _passportImages?.clear();
    return null;
  }, success: 'Pasport rasmi saqlandi');

  Future<void> cancelSale() => run(() async {
    await _cancelSale(saleId);
    return cancelled;
  }, success: 'Sotuv bekor qilindi, mashina omborga qaytdi');
}

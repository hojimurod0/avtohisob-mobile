import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/action_cubit.dart';
import '../../../../core/error/app_failure.dart';
import '../../../costs/domain/logic/costs.dart' show carCostOf;
import '../../../costs/domain/usecases/costs_usecases.dart';
import '../../../sales/domain/repositories/passport_image_repository.dart';
import '../../../sales/domain/repositories/photo_repository.dart';
import '../../domain/entities/car.dart';
import '../../domain/logic/car_validation.dart';
import '../../domain/usecases/inventory_usecases.dart';

class CarFormState extends Equatable {
  const CarFormState({this.errors = const {}, this.action = const ActionState(), this.purchasePrice});

  /// Maydon ostida ko'rsatiladigan xatolar.
  final Map<CarField, String> errors;
  final ActionState action;

  /// Tahrirlashda serverdan o'qilgan olingan narxi (null — hali o'qilmagan yoki yangi mashina).
  final int? purchasePrice;

  CarFormState copyWith({Map<CarField, String>? errors, ActionState? action, int? purchasePrice}) => CarFormState(
    errors: errors ?? this.errors,
    action: action ?? this.action,
    purchasePrice: purchasePrice ?? this.purchasePrice,
  );

  @override
  List<Object?> get props => [errors, action, purchasePrice];
}

class CarFormCubit extends Cubit<CarFormState> {
  CarFormCubit({
    required SaveCar saveCar,
    GetCarExpenses? getExpenses,
    SetPurchasePrice? setPurchasePrice,
    PhotoRepository? photos,
    PassportImageRepository? passportImages,
  }) : _saveCar = saveCar,
       _getExpenses = getExpenses,
       _setPurchasePrice = setPurchasePrice,
       _photos = photos,
       _passportImages = passportImages,
       super(const CarFormState());

  final SaveCar _saveCar;
  final GetCarExpenses? _getExpenses;
  final SetPurchasePrice? _setPurchasePrice;
  final PhotoRepository? _photos;
  final PassportImageRepository? _passportImages;

  Future<String?> pickPhoto(PhotoSource source) async => _photos?.pick(source);

  Future<void> deletePhoto(String path) async => _photos?.delete(path);

  /// Tahrirlash: olingan narxini xarajatlardan o'qiydi ("Mashina olingan narxi" yozuvi).
  Future<void> loadPurchasePrice(Car car) async {
    if (car.id == null) return;
    // v3 server olingan narxni mashina bilan beradi — internet bo'lmasa ham maydon darhol to'ladi.
    if (car.costTotal != null) emit(state.copyWith(purchasePrice: car.purchasePrice));
    if (_getExpenses == null) return;
    try {
      final list = await _getExpenses(car.id!);
      if (!isClosed) emit(state.copyWith(purchasePrice: carCostOf(car: car, expenses: list).purchase));
    } catch (_) {
      // Internet yo'q — maydon bo'sh qoladi; bo'sh qoldirilsa olingan narxi o'zgartirilmaydi.
    }
  }

  /// Foydalanuvchi maydonni tuzatganda uning xatosi yo'qoladi.
  void fieldEdited(CarField field) {
    if (state.errors.containsKey(field)) emit(state.copyWith(errors: Map.of(state.errors)..remove(field)));
  }

  /// [purchasePrice] — olingan narxi o'zgargan bo'lsa (null — o'zgartirilmaydi). Avval mashina saqlanadi,
  /// keyin "Mashina olingan narxi" xarajati almashtiriladi.
  Future<void> save(Car car, {int? purchasePrice}) async {
    if (state.action.isBusy) return;
    // Avval tez tekshiruv: xato bo'lsa serverga murojaat qilinmaydi.
    final local = validateCar(car);
    if (local.isNotEmpty) {
      emit(
        state.copyWith(
          errors: local,
          action: state.action.next(ActionStatus.failure, message: 'Belgilangan maydonlarni to‘g‘rilang'),
        ),
      );
      return;
    }
    emit(state.copyWith(errors: const {}, action: state.action.next(ActionStatus.busy)));
    try {
      final saved = await _saveCar.save(car);
      final photosOk = saved.photosOk;
      _passportImages?.clear();
      var purchaseOk = true;
      if (purchasePrice != null && _setPurchasePrice != null) {
        try {
          await _setPurchasePrice(carId: saved.id, amount: purchasePrice, date: car.createdAt);
        } catch (_) {
          purchaseOk = false;
        }
      }
      final message = !purchaseOk
          ? 'Mashina saqlandi, lekin olingan narxi saqlanmadi. Mashina sahifasidan qayta kiriting'
          : !photosOk
          ? 'Ma‘lumot saqlandi, lekin pasport rasmi yuklanmadi. Mashina sahifasidan qayta yuklang'
          : car.id == null
          ? 'Mashina omborga qo‘shildi'
          : 'O‘zgarishlar saqlandi';
      emit(state.copyWith(action: state.action.next(ActionStatus.success, message: message)));
    } on CarValidationFailure catch (e) {
      emit(
        state.copyWith(
          errors: e.fields,
          action: state.action.next(ActionStatus.failure, message: e.message),
        ),
      );
    } on AppFailure catch (e) {
      emit(state.copyWith(action: state.action.next(ActionStatus.failure, message: e.message)));
    } catch (e) {
      // Kutilmagan xato (masalan, server javobi o'qilmadi): tugma "band" holatida qotib qolmasin.
      emit(state.copyWith(action: state.action.next(ActionStatus.failure, message: 'Mashina saqlanmadi. Qayta urinib ko‘ring')));
    }
  }
}

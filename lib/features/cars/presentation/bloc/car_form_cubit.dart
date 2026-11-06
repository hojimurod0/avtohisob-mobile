import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/car.dart';
import '../../domain/logic/car_validation.dart';
import '../../domain/usecases/inventory_usecases.dart';
import '../../../../core/bloc/action_cubit.dart';
import '../../../sales/presentation/widgets/passport_photo.dart' show PassportImage;

class CarFormState extends Equatable {
  const CarFormState({this.errors = const {}, this.action = const ActionState()});

  /// Maydon ostida ko'rsatiladigan xatolar.
  final Map<CarField, String> errors;
  final ActionState action;

  CarFormState copyWith({Map<CarField, String>? errors, ActionState? action}) =>
      CarFormState(errors: errors ?? this.errors, action: action ?? this.action);

  @override
  List<Object?> get props => [errors, action];
}

class CarFormCubit extends Cubit<CarFormState> {
  CarFormCubit({required SaveCar saveCar}) : _saveCar = saveCar, super(const CarFormState());

  final SaveCar _saveCar;

  /// Foydalanuvchi maydonni tuzatganda uning xatosi yo'qoladi.
  void fieldEdited(CarField field) {
    if (state.errors.containsKey(field)) emit(state.copyWith(errors: Map.of(state.errors)..remove(field)));
  }

  Future<void> save(Car car) async {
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
      final photosOk = await _saveCar(car);
      PassportImage.refresh();
      final message = !photosOk
          ? 'Ma’lumot saqlandi, lekin pasport rasmi yuklanmadi. Mashina sahifasidan qayta yuklang'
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

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../error/app_failure.dart';

enum ActionStatus { idle, busy, success, failure }

/// Bir martalik amal holati: saqlash, o'chirish, sotish...
/// [id] har yangi natijada oshadi, shuning uchun bir xil xabar ham qayta ko'rsatiladi.
class ActionState extends Equatable {
  const ActionState({this.status = ActionStatus.idle, this.message, this.id = 0, this.result});

  final ActionStatus status;
  final String? message;
  final int id;

  /// Muvaffaqiyatli amal natijasi (masalan, yangi sotuv id'si).
  final Object? result;

  bool get isBusy => status == ActionStatus.busy;

  ActionState next(ActionStatus status, {String? message, Object? result}) =>
      ActionState(status: status, message: message, id: id + 1, result: result);

  @override
  List<Object?> get props => [status, message, id, result];
}

/// Use case'ni chaqirib, natijani [ActionState] ga aylantiradi.
/// Xatolar shu yerda tutiladi, ekranlar faqat holatni tinglaydi.
class ActionCubit extends Cubit<ActionState> {
  ActionCubit() : super(const ActionState());

  @protected
  Future<bool> run(Future<Object?> Function() task, {String? success}) async {
    if (state.isBusy) return false;
    emit(state.next(ActionStatus.busy));
    try {
      final result = await task();
      if (!isClosed) emit(state.next(ActionStatus.success, message: success, result: result));
      return true;
    } on AppFailure catch (e) {
      if (!isClosed) emit(state.next(ActionStatus.failure, message: e.message));
    } catch (e, stack) {
      debugPrint('Amal bajarilmadi: $e\n$stack');
      if (!isClosed) emit(state.next(ActionStatus.failure, message: 'Kutilmagan xatolik. Qaytadan urinib ko‘ring'));
    }
    return false;
  }
}

import 'package:flutter/foundation.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/utils/dates.dart';
import '../../domain/entities/payment.dart';
import '../../domain/usecases/sales_usecases.dart';
import '../../../../core/bloc/action_cubit.dart';

class PaymentState extends Equatable {
  const PaymentState({this.method = PaymentMethod.cash, this.action = const ActionState()});

  final PaymentMethod method;
  final ActionState action;

  PaymentState copyWith({PaymentMethod? method, ActionState? action}) =>
      PaymentState(method: method ?? this.method, action: action ?? this.action);

  @override
  List<Object?> get props => [method, action];
}

typedef PaymentSuccessData = ({
  int amount,
  String currency,
  PaymentMethod method,
  DateTime date,
  String note,
  String receiptNumber,
  int remainingAfter,
});

class PaymentCubit extends Cubit<PaymentState> {
  PaymentCubit({required this.saleId, required AddPayment addPayment}) : _addPayment = addPayment, super(const PaymentState());

  final int saleId;
  final AddPayment _addPayment;

  void methodChanged(PaymentMethod method) => emit(state.copyWith(method: method));

  Future<void> submit({
    required int amount,
    String currency = 'UZS',
    DateTime? date,
    String note = '',
    required int remainingBefore,
  }) async {
    if (state.action.isBusy) return;
    emit(state.copyWith(action: state.action.next(ActionStatus.busy)));
    try {
      final paymentDate = date ?? today();
      final receiptNumber = await _addPayment(
        saleId: saleId,
        amount: amount,
        date: paymentDate,
        method: state.method,
        note: note,
        currency: currency,
      );
      final remainingAfter = (remainingBefore - amount).clamp(0, remainingBefore);
      final PaymentSuccessData result = (
        amount: amount,
        currency: currency,
        method: state.method,
        date: paymentDate,
        note: note,
        receiptNumber: receiptNumber,
        remainingAfter: remainingAfter,
      );
      emit(state.copyWith(action: state.action.next(ActionStatus.success, result: result)));
    } on AppFailure catch (e) {
      emit(state.copyWith(action: state.action.next(ActionStatus.failure, message: e.message)));
    } catch (e) {
      debugPrint('To‘lov saqlanmadi: $e');
      emit(state.copyWith(action: state.action.next(ActionStatus.failure, message: 'To‘lov saqlanmadi. Qaytadan urinib ko‘ring')));
    }
  }
}

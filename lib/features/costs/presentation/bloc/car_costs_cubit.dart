import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/action_cubit.dart';
import '../../../../core/error/app_failure.dart';
import '../../../cars/domain/entities/car.dart';
import '../../domain/entities/car_expense.dart';
import '../../domain/logic/costs.dart';
import '../../domain/usecases/costs_usecases.dart';

class CarCostsState extends Equatable {
  const CarCostsState({this.expenses, this.loading = false, this.error, this.action = const ActionState()});

  /// null — hali yuklanmagan.
  final List<CarExpense>? expenses;
  final bool loading;

  /// Yuklash xatosi (internet yo'q).
  final String? error;
  final ActionState action;

  /// Olingan narxdan boshqa xarajatlar, yangisi birinchi.
  List<CarExpense> get extras => (expenses ?? const <CarExpense>[]).where((e) => !e.isPurchase).toList();

  CarCost costOf(Car? car) => carCostOf(car: car, expenses: expenses);

  CarCostsState copyWith({List<CarExpense>? expenses, bool? loading, String? Function()? error, ActionState? action}) => CarCostsState(
    expenses: expenses ?? this.expenses,
    loading: loading ?? this.loading,
    error: error != null ? error() : this.error,
    action: action ?? this.action,
  );

  @override
  List<Object?> get props => [expenses, loading, error, action];
}

/// Bitta mashina tannarxi: xarajatlar ro'yxati, qo'shish, o'chirish va olingan narxni o'zgartirish.
/// Mashina sahifasida va sotish formasida ("shu narxda foyda") ishlatiladi.
class CarCostsCubit extends Cubit<CarCostsState> {
  CarCostsCubit({
    required this.carId,
    required GetCarExpenses getExpenses,
    AddCarExpense? addExpense,
    DeleteCarExpense? deleteExpense,
    SetPurchasePrice? setPurchasePrice,
  }) : _getExpenses = getExpenses,
       _addExpense = addExpense,
       _deleteExpense = deleteExpense,
       _setPurchasePrice = setPurchasePrice,
       super(const CarCostsState());

  final int carId;
  final GetCarExpenses _getExpenses;
  final AddCarExpense? _addExpense;
  final DeleteCarExpense? _deleteExpense;
  final SetPurchasePrice? _setPurchasePrice;

  /// Yuklash davomida kelgan so'rov (masalan, yangilash) — tugagach yana bir marta bajariladi.
  bool? _pendingRefresh;

  Future<void> load({bool refresh = false}) async {
    if (state.loading) {
      _pendingRefresh = (_pendingRefresh ?? false) || refresh;
      return;
    }
    emit(state.copyWith(loading: true));
    try {
      final list = await _getExpenses(carId, refresh: refresh);
      if (!isClosed) emit(state.copyWith(expenses: list, loading: false, error: () => null));
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(loading: false, error: () => e is AppFailure ? e.message : 'Xarajatlarni yuklab bo‘lmadi'));
      }
    }
    final again = _pendingRefresh;
    _pendingRefresh = null;
    if (again != null && !isClosed) await load(refresh: again);
  }

  Future<bool> addExpense({required String title, required int amount, required DateTime date}) => _run(
    () => _addExpense!(carId: carId, title: title, amount: amount, date: date),
    success: 'Xarajat qo‘shildi',
  );

  Future<bool> deleteExpense(CarExpense expense) => _run(() => _deleteExpense!(expense), success: 'Xarajat o‘chirildi');

  Future<bool> setPurchasePrice(int amount, {required DateTime date}) => _run(
    () => _setPurchasePrice!(carId: carId, amount: amount, date: date),
    success: 'Olingan narxi saqlandi',
  );

  Future<bool> _run(Future<void> Function() task, {required String success}) async {
    if (state.action.isBusy) return false;
    emit(state.copyWith(action: state.action.next(ActionStatus.busy)));
    try {
      await task();
      final list = await _getExpenses(carId, refresh: true);
      if (!isClosed) {
        emit(
          state.copyWith(
            expenses: list,
            error: () => null,
            action: state.action.next(ActionStatus.success, message: success),
          ),
        );
      }
      return true;
    } on AppFailure catch (e) {
      if (!isClosed) emit(state.copyWith(action: state.action.next(ActionStatus.failure, message: e.message)));
    } catch (e, stack) {
      debugPrint('Xarajat amali bajarilmadi: $e\n$stack');
      if (!isClosed) {
        emit(state.copyWith(action: state.action.next(ActionStatus.failure, message: 'Kutilmagan xatolik. Qaytadan urinib ko‘ring')));
      }
    }
    return false;
  }
}

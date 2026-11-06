import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/action_cubit.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/utils/dates.dart';
import '../../../cars/domain/entities/car.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../domain/entities/car_expense.dart';
import '../../domain/entities/overhead.dart';
import '../../domain/logic/costs.dart';
import '../../domain/usecases/costs_usecases.dart';

class ProfitState extends Equatable {
  const ProfitState({
    required this.period,
    this.expenses = const {},
    this.overheads = const [],
    this.loading = false,
    this.ready = false,
    this.action = const ActionState(),
  });

  /// Tanlangan davr: oy, yil yoki butun davr.
  final ProfitPeriod period;

  /// Mashina bo'yicha yuklangan xarajatlar (yo'q — yuklanmagan yoki xarajat yozuvi yo'q).
  final Map<int, List<CarExpense>> expenses;
  final List<Overhead> overheads;

  /// Xarajatlar yuklanmoqda.
  final bool loading;

  /// Birinchi yuklash tugadi (undan oldin nollar ko'rsatilmaydi).
  final bool ready;

  /// Umumiy xarajat qo'shish / o'chirish natijasi.
  final ActionState action;

  ProfitState copyWith({
    ProfitPeriod? period,
    Map<int, List<CarExpense>>? expenses,
    List<Overhead>? overheads,
    bool? loading,
    bool? ready,
    ActionState? action,
  }) => ProfitState(
    period: period ?? this.period,
    expenses: expenses ?? this.expenses,
    overheads: overheads ?? this.overheads,
    loading: loading ?? this.loading,
    ready: ready ?? this.ready,
    action: action ?? this.action,
  );

  @override
  List<Object?> get props => [period, expenses, overheads, loading, ready, action];
}

/// "Foyda va xarajatlar" sahifasi: davr tanlash, kerakli mashinalar xarajatlarini yuklash, umumiy xarajatlar.
/// Mashinalar va sotuvlar [InventoryBloc] / [SalesBloc] dan keladi ([sync]); hisob — `costs.dart` dagi sof funksiyalar.
class ProfitCubit extends Cubit<ProfitState> {
  ProfitCubit({
    required LoadCarsExpenses loadExpenses,
    required GetOverheads getOverheads,
    required AddOverhead addOverhead,
    required DeleteOverhead deleteOverhead,
    DateTime? now,
  }) : _loadExpenses = loadExpenses,
       _getOverheads = getOverheads,
       _addOverhead = addOverhead,
       _deleteOverhead = deleteOverhead,
       super(ProfitState(period: ProfitPeriod.monthOf(now ?? today())));

  final LoadCarsExpenses _loadExpenses;
  final GetOverheads _getOverheads;
  final AddOverhead _addOverhead;
  final DeleteOverhead _deleteOverhead;

  List<Car> _cars = const [];

  /// Foyda hisobiga kerakli mashinalar: sotilganlar (avvalgi shartnomalardan tashqari) va ombordagilar.
  static List<Car> relevantCars(List<Car> cars, List<Sale> sales) {
    final sold = {
      for (final s in sales)
        if (!s.isLegacy) s.carId,
    };
    return cars.where((c) => c.inStock || sold.contains(c.id)).toList();
  }

  /// Ombor yoki sotuvlar yangilandi: yangi (yoki o'zgargan) mashinalar xarajatlari yuklanadi.
  Future<void> sync(List<Car> cars, List<Sale> sales) async {
    _cars = relevantCars(cars, sales);
    await _load();
  }

  /// Pastga tortib yangilash: hammasi serverdan qayta.
  Future<void> refresh() async {
    await Future.wait([_load(refresh: true), loadOverheads()]);
  }

  Future<void> loadOverheads() async {
    try {
      final list = await _getOverheads();
      if (!isClosed) emit(state.copyWith(overheads: list));
    } catch (e) {
      debugPrint('Umumiy xarajatlar o‘qilmadi: $e');
    }
  }

  bool _busy = false;
  bool _again = false;

  Future<void> _load({bool refresh = false}) async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      var force = refresh;
      do {
        _again = false;
        if (!isClosed) emit(state.copyWith(loading: true));
        final loaded = await _loadExpenses(_cars, known: state.expenses, refresh: force);
        force = false;
        if (isClosed) return;
        emit(state.copyWith(expenses: {...state.expenses, ...loaded}, loading: false, ready: true));
      } while (_again && !isClosed);
    } finally {
      _busy = false;
    }
  }

  void setMode(ProfitMode mode) {
    final now = today();
    final p = state.period;
    final year = p.mode == ProfitMode.all ? now.year : p.year;
    emit(
      state.copyWith(
        period: switch (mode) {
          ProfitMode.all => const ProfitPeriod.all(),
          ProfitMode.year => ProfitPeriod.year(year),
          ProfitMode.month => p.mode == ProfitMode.month ? p : ProfitPeriod.monthOf(year == now.year ? now : DateTime(year, 12)),
        },
      ),
    );
  }

  /// Oldingi / keyingi oy yoki yil (kelajakka o'tilmaydi).
  void shift(int n) {
    if (n > 0 && !state.period.isBefore(today())) return;
    emit(state.copyWith(period: state.period.shift(n)));
  }

  /// Diagrammadagi ustun bosildi — o'sha oy hisoboti.
  void openPeriod(ProfitPeriod period) => emit(state.copyWith(period: period));

  Future<bool> addOverhead({required String category, required int amount, required DateTime date, String note = ''}) => _run(
    () => _addOverhead(category: category, amount: amount, date: date, note: note),
    success: 'Xarajat qo‘shildi',
  );

  Future<bool> deleteOverhead(String id) => _run(() => _deleteOverhead(id), success: 'Xarajat o‘chirildi');

  Future<bool> _run(Future<void> Function() task, {required String success}) async {
    if (state.action.isBusy) return false;
    emit(state.copyWith(action: state.action.next(ActionStatus.busy)));
    try {
      await task();
      final list = await _getOverheads();
      if (!isClosed) {
        emit(
          state.copyWith(
            overheads: list,
            action: state.action.next(ActionStatus.success, message: success),
          ),
        );
      }
      return true;
    } on AppFailure catch (e) {
      if (!isClosed) emit(state.copyWith(action: state.action.next(ActionStatus.failure, message: e.message)));
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(action: state.action.next(ActionStatus.failure, message: 'Xarajat saqlanmadi. Qayta urinib ko‘ring')));
      }
    }
    return false;
  }
}

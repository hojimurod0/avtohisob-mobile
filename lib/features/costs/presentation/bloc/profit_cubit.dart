import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
    this.loading = false,
    this.ready = false,
    this.overheads = const [],
  });

  /// Tanlangan davr: oy, yil yoki butun davr.
  final ProfitPeriod period;

  /// Mashina bo'yicha yuklangan xarajatlar (yo'q — yuklanmagan yoki xarajat yozuvi yo'q).
  final Map<int, List<CarExpense>> expenses;

  /// Xarajatlar yuklanmoqda.
  final bool loading;

  /// Birinchi yuklash tugadi (undan oldin nollar ko'rsatilmaydi).
  final bool ready;

  /// Umumiy xarajatlar (serverdan).
  final List<Overhead> overheads;

  ProfitState copyWith({
    ProfitPeriod? period,
    Map<int, List<CarExpense>>? expenses,
    bool? loading,
    bool? ready,
    List<Overhead>? overheads,
  }) => ProfitState(
    period: period ?? this.period,
    expenses: expenses ?? this.expenses,
    loading: loading ?? this.loading,
    ready: ready ?? this.ready,
    overheads: overheads ?? this.overheads,
  );

  @override
  List<Object?> get props => [period, expenses, loading, ready, overheads];
}

/// "Foyda" bo'limi: davr tanlash va sotilgan mashinalar xarajatlarini yuklash.
/// Xarajat bu yerda qo'shilmaydi — faqat mashina sahifasida. Mashinalar va sotuvlar [InventoryBloc] / [SalesBloc] dan
/// keladi ([sync]); hisob — `costs.dart` dagi sof funksiyalar.
class ProfitCubit extends Cubit<ProfitState> {
  ProfitCubit({
    required LoadCarsExpenses loadExpenses,
    GetOverheads? getOverheads,
    AddOverhead? addOverhead,
    DeleteOverhead? deleteOverhead,
    DateTime? now,
  }) : _loadExpenses = loadExpenses,
       _getOverheads = getOverheads,
       _addOverhead = addOverhead,
       _deleteOverhead = deleteOverhead,
       super(ProfitState(period: ProfitPeriod.monthOf(now ?? today()))) {
    _loadOverheads();
  }

  final LoadCarsExpenses _loadExpenses;
  final GetOverheads? _getOverheads;
  final AddOverhead? _addOverhead;
  final DeleteOverhead? _deleteOverhead;

  Future<void> _loadOverheads({bool refresh = false}) async {
    final get = _getOverheads;
    if (get == null) return;
    try {
      final items = await get(refresh: refresh);
      if (!isClosed) emit(state.copyWith(overheads: items));
    } catch (_) {
      // Internet yo'q — ro'yxat keyingi yangilashda qayta so'raladi.
    }
  }

  /// Umumiy xarajat qo'shadi. Xato bo'lsa — matni qaytadi (null — saqlandi).
  Future<String?> addOverhead({required String category, required int amount, required DateTime date, String note = ''}) =>
      _overheadAction(() => _addOverhead!(category: category, amount: amount, date: date, note: note));

  Future<String?> removeOverhead(String id) => _overheadAction(() => _deleteOverhead!(id));

  Future<String?> _overheadAction(Future<void> Function() task) async {
    try {
      await task();
      await _loadOverheads(refresh: true);
      return null;
    } on AppFailure catch (e) {
      return e.message;
    } catch (_) {
      return 'Kutilmagan xatolik. Qaytadan urinib ko‘ring';
    }
  }

  List<Car> _cars = const [];

  /// Foyda hisobiga kerakli mashinalar: sotilganlar (avvalgi shartnomalardan tashqari).
  static List<Car> relevantCars(List<Car> cars, List<Sale> sales) {
    final sold = {
      for (final s in sales)
        if (!s.isLegacy) s.carId,
    };
    final found = cars.where((c) => sold.contains(c.id)).toList();
    // Ro'yxatda yo'q mashina (server ro'yxatiga tushmagan) — baribir xarajatlari so'raladi,
    // aks holda sotuv "Yuklanmoqda…" holatida qolib ketardi.
    final known = {for (final c in found) c.id};
    for (final s in sales) {
      if (s.isLegacy || known.contains(s.carId)) continue;
      known.add(s.carId);
      found.add(Car(id: s.carId, model: '', price: 0, status: CarStatus.sold, createdAt: s.saleDate));
    }
    return found;
  }

  /// Ombor yoki sotuvlar yangilandi: yangi (yoki o'zgargan) mashinalar xarajatlari yuklanadi.
  Future<void> sync(List<Car> cars, List<Sale> sales) async {
    _cars = relevantCars(cars, sales);
    await _load();
  }

  /// Pastga tortib yangilash: hammasi serverdan qayta.
  Future<void> refresh() async {
    await Future.wait([_load(refresh: true), _loadOverheads(refresh: true)]);
  }

  bool _busy = false;
  bool _again = false;

  /// Yuklash davomida kelgan "pastga tortib yangilash" — navbatdagi aylanishda majburiy qayta yuklanadi.
  bool _forceAgain = false;

  Future<void> _load({bool refresh = false}) async {
    if (_busy) {
      _again = true;
      _forceAgain = _forceAgain || refresh;
      return;
    }
    _busy = true;
    try {
      var force = refresh;
      do {
        _again = false;
        if (!isClosed) emit(state.copyWith(loading: true));
        final loaded = await _loadExpenses(_cars, known: state.expenses, refresh: force);
        force = _forceAgain;
        _forceAgain = false;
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
}

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/utils/dates.dart';
import '../../../cars/domain/entities/car.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../domain/entities/car_expense.dart';
import '../../domain/entities/overhead.dart';
import '../../../reports/domain/entities/profit_report.dart';
import '../../../reports/domain/usecases/get_profit_report.dart';
import '../../../reports/presentation/bloc/report_loader.dart';
import '../../domain/logic/costs.dart';
import '../../domain/logic/profit_ranges.dart';
import '../../domain/usecases/costs_usecases.dart';

class ProfitState extends Equatable {
  const ProfitState({
    required this.period,
    this.expenses = const {},
    this.loading = false,
    this.ready = false,
    this.overheads = const [],
    this.reports = const {},
  });

  /// Tanlangan davr: oy, yil yoki butun davr.
  final ProfitPeriod period;

  /// Mashina bo'yicha yuklangan xarajatlar (yo'q — yuklanmagan yoki xarajat yozuvi yo'q).
  final Map<int, List<CarExpense>> expenses;

  /// Xarajatlar yuklanmoqda.
  final bool loading;

  /// Birinchi yuklash tugadi (undan oldin nollar ko'rsatilmaydi).
  final bool ready;

  /// Umumiy xarajatlar ro'yxati (serverdan; jami — [main] hisobotida).
  final List<Overhead> overheads;

  /// Davr hisobotlari (`GET /reports/profit`) — BL-01: foyda, sof foyda va umumiy xarajat jami faqat shu yerdan.
  final Map<ReportRange, ReportView> reports;

  /// Tanlangan davr ko'rsatkichlari so'raladigan hisobot ([profitMainRange]).
  ReportView get main => reports[profitMainRange(period)] ?? ReportView.pending;

  /// Diagramma hisoboti ([profitChartRange]).
  ReportView chart(DateTime now) => reports[profitChartRange(period, now)] ?? ReportView.pending;

  /// Tanlangan davr ko'rsatkichlari (server javobi bo'lmasa — null).
  ProfitFigures? get figures {
    final r = main.report;
    return r == null ? null : periodFigures(r, period);
  }

  ProfitState copyWith({
    ProfitPeriod? period,
    Map<int, List<CarExpense>>? expenses,
    bool? loading,
    bool? ready,
    List<Overhead>? overheads,
    Map<ReportRange, ReportView>? reports,
  }) => ProfitState(
    period: period ?? this.period,
    expenses: expenses ?? this.expenses,
    loading: loading ?? this.loading,
    ready: ready ?? this.ready,
    overheads: overheads ?? this.overheads,
    reports: reports ?? this.reports,
  );

  @override
  List<Object?> get props => [period, expenses, loading, ready, overheads, reports];
}

/// "Foyda" bo'limi: davr tanlash, davr hisoboti serverdan (`GET /reports/profit`, BL-01) va sotilgan mashinalar
/// ro'yxati uchun xarajatlar. Davr jami (foyda, sof foyda, umumiy xarajat, diagramma) ilovada hisoblanmaydi.
/// Xarajat bu yerda qo'shilmaydi — faqat mashina sahifasida. Mashinalar va sotuvlar [InventoryBloc] / [SalesBloc] dan
/// keladi ([sync]).
class ProfitCubit extends Cubit<ProfitState> {
  ProfitCubit({
    required LoadCarsExpenses loadExpenses,
    required GetProfitReport getReport,
    GetOverheads? getOverheads,
    AddOverhead? addOverhead,
    DeleteOverhead? deleteOverhead,
    DateTime? now,
  }) : _loadExpenses = loadExpenses,
       _getOverheads = getOverheads,
       _addOverhead = addOverhead,
       _deleteOverhead = deleteOverhead,
       super(ProfitState(period: ProfitPeriod.monthOf(now ?? today()))) {
    _reports = ReportLoader(getReport, (range, view) {
      if (!isClosed) emit(state.copyWith(reports: {...state.reports, range: view}));
    });
    _loadOverheads();
  }

  late final ReportLoader _reports;

  /// Hozirgi davr uchun kerakli hisobotlar.
  List<ReportRange> get _visible => [profitMainRange(state.period), profitChartRange(state.period, today())];

  /// Bo'lim ekranda ko'rindi / yashirindi. Ko'rinmaguncha hisobot so'ralmaydi.
  Future<void> setActive(bool value) async {
    _reports.active = value;
    if (value) await _reports.ensure(_visible);
  }

  /// Hisobot xato bo'lsa — "Qayta urinish".
  Future<void> retryReports() => _reports.ensure(_visible, force: true);

  /// Ma'lumot o'zgardi (sotuv, to'lov, xarajat): ko'rinib turgan hisobotlar qayta so'raladi.
  Future<void> _reloadReports() {
    final visible = _visible.toSet();
    if (!isClosed) {
      emit(
        state.copyWith(
          reports: {
            for (final e in state.reports.entries)
              if (visible.contains(e.key)) e.key: e.value,
          },
        ),
      );
    }
    return _reports.invalidate(visible);
  }

  @override
  Future<void> close() {
    _reports.close();
    return super.close();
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
      await Future.wait([_loadOverheads(refresh: true), _reloadReports()]);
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

  List<Car>? _lastCars;
  List<Sale>? _lastSales;

  /// Ombor yoki sotuvlar yangilandi: yangi (yoki o'zgargan) mashinalar xarajatlari yuklanadi. Birinchi chaqiruvdan
  /// keyingi haqiqiy o'zgarishda (boshqa ro'yxat) davr hisoboti ham serverdan qayta so'raladi.
  Future<void> sync(List<Car> cars, List<Sale> sales) async {
    final changed = _lastSales != null && (!identical(cars, _lastCars) || !identical(sales, _lastSales));
    _lastCars = cars;
    _lastSales = sales;
    _cars = relevantCars(cars, sales);
    await Future.wait([_load(), if (changed) _reloadReports()]);
  }

  /// Pastga tortib yangilash: hammasi serverdan qayta.
  Future<void> refresh() async {
    await Future.wait([_load(refresh: true), _loadOverheads(refresh: true), _reloadReports()]);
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
    _reports.ensure(_visible);
  }

  /// Oldingi / keyingi oy yoki yil (kelajakka o'tilmaydi).
  void shift(int n) {
    if (n > 0 && !state.period.isBefore(today())) return;
    emit(state.copyWith(period: state.period.shift(n)));
    _reports.ensure(_visible);
  }

  /// Diagrammadagi ustun bosildi — o'sha oy hisoboti.
  void openPeriod(ProfitPeriod period) {
    emit(state.copyWith(period: period));
    _reports.ensure(_visible);
  }
}

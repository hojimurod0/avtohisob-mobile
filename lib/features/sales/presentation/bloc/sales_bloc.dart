import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/events/data_changes.dart';
import '../../../../core/utils/dates.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/sale.dart';
import '../../domain/logic/insights.dart' as insights;
import '../../domain/logic/installment.dart';
import '../../domain/repositories/sales_repository.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart' show LoadStatus, errorText, retryDelay;

sealed class SalesEvent {
  const SalesEvent();
}

final class SalesStarted extends SalesEvent {
  const SalesStarted();
}

/// Ma'lumot o'zgarganda yoki ilova qayta ochilganda (yangi kun boshlangan bo'lishi mumkin).
final class SalesRefreshed extends SalesEvent {
  const SalesRefreshed({this.done});

  /// "Pastga tortib yangilash" uchun: yuklash tugaganda yakunlanadi (ma'lumot o'zgarmasa ham).
  final Completer<void>? done;
}

class SalesState extends Equatable {
  const SalesState({
    this.status = LoadStatus.loading,
    this.sales = const [],
    this.cancelled = const [],
    this.payments = const {},
    this.summaries = const {},
    this.asOf,
    this.error,
  });

  /// Oxirgi yuklash xatosi — ekranda banner.
  final String? error;

  final LoadStatus status;
  /// Faol va yopilgan sotuvlar (bekor qilinganlarsiz).
  final List<Sale> sales;

  /// M-1: bekor qilingan sotuvlar — faqat ko'rish va kassa (to'lovlar tarixi, qaytarish) uchun;
  /// qarz, kechikish va ro'yxatlarga kirmaydi. To'lovlari [payments] da.
  final List<Sale> cancelled;
  final Map<int, List<Payment>> payments;

  /// Qarz, grafik va kechikish saqlanmaydi: har yuklashda to'lovlardan hisoblanadi.
  final Map<int, SaleSummary> summaries;
  final DateTime? asOf;

  Sale? saleById(int id) => sales.where((s) => s.id == id).firstOrNull ?? cancelled.where((s) => s.id == id).firstOrNull;

  Sale? saleForCar(int carId) => sales.where((s) => s.carId == carId).firstOrNull;

  List<Payment> paymentsOf(int saleId) => payments[saleId] ?? const [];

  SaleSummary summaryOf(Sale sale) => summaries[sale.id]!;

  List<Sale> get overdue => insights.overdueSales(sales, summaries);

  List<Sale> get dueToday => insights.dueToday(sales, summaries, asOf: asOf);

  List<Sale> get dueInOneDay => insights.dueInOneDay(sales, summaries, asOf: asOf);

  List<Sale> get debtors => sales.where((s) => s.isPlan && !summaryOf(s).isClosed).toList();

  int get activePlans => sales.where((s) => s.isPlan && !summaryOf(s).isClosed).length;

  /// Bugun kutilayotgan umumiy summa.
  int get todayExpectedTotal => dueToday.fold(0, (sum, s) => sum + (summaryOf(s).next?.left ?? 0));

  /// Bugun amalda qabul qilingan summa.
  int get todayCollectedTotal {
    final now = asOf ?? today();
    var sum = 0;
    for (final list in payments.values) {
      for (final p in list) {
        if (!p.isVoided && p.date.year == now.year && p.date.month == now.month && p.date.day == now.day) {
          sum += p.effectiveAmount;
        }
      }
    }
    return sum;
  }

  /// Kechikkan to'lovlarning umumiy summasi.
  int get overdueTotal => overdue.fold(0, (sum, s) => sum + summaryOf(s).overdueAmount);

  /// Barcha shartnomalar bo'yicha umumiy qoldiq qarz.
  int get totalRemainingDebt => summaries.values.fold(0, (sum, s) => sum + s.remaining);

  @override
  List<Object?> get props => [status, sales, cancelled, payments, summaries, asOf, error];
}

/// Yozuvdan keyin: faqat [change] dagi shartnomalar qayta o'qiladi (M-1).
final class SalesChanged extends SalesEvent {
  const SalesChanged(this.change);

  final DataChange change;
}

class SalesBloc extends Bloc<SalesEvent, SalesState> {
  SalesBloc(this._repository) : super(const SalesState()) {
    on<SalesStarted>(_onStarted);
    on<SalesRefreshed>((e, emit) => _run(const DataChange.all(), e.done, emit));
    on<SalesChanged>((e, emit) => _run(e.change, null, emit));
  }

  final SalesRepository _repository;
  StreamSubscription<void>? _changes;
  Timer? _retry;

  Future<void> _onStarted(SalesStarted event, Emitter<SalesState> emit) async {
    _changes ??= _repository.changes.listen((c) => add(SalesChanged(c)));
    await _run(const DataChange.all(), null, emit);
  }

  bool _loading = false;
  DataChange _pending = DataChange.none;

  /// Bir vaqtda faqat bitta yuklash: ketma-ket o'zgarishlar birlashadi (server daqiqasiga 100 so'rov chegarasi).
  Future<void> _run(DataChange change, Completer<void>? done, Emitter<SalesState> emit) async {
    if (done != null) _waiters.add(done);
    _pending = _pending.merge(change);
    if (_loading) return;
    _loading = true;
    try {
      while (!_pending.isEmpty && !isClosed) {
        final next = _pending;
        _pending = DataChange.none;
        if (next.all || state.status != LoadStatus.ready) {
          await _load(emit);
        } else if (next.sales.isNotEmpty && !await _patch(next.sales, emit)) {
          await _load(emit);
        }
      }
    } finally {
      _loading = false;
      for (final w in _waiters) {
        if (!w.isCompleted) w.complete();
      }
      _waiters.clear();
    }
  }

  final List<Completer<void>> _waiters = [];

  Future<void> _load(Emitter<SalesState> emit) async {
    _retry?.cancel();
    try {
      final now = today();
      final all = await _repository.getSales();
      final sales = [for (final s in all) if (!s.isCancelled) s];
      final cancelled = [for (final s in all) if (s.isCancelled) s];
      final grouped = <int, List<Payment>>{};
      for (final p in await _repository.getPayments()) {
        grouped.putIfAbsent(p.saleId, () => []).add(p);
      }
      final summaries = {for (final s in all) s.id!: summarizeSale(s, grouped[s.id] ?? const [], asOf: now)};
      emit(
        SalesState(status: LoadStatus.ready, sales: sales, cancelled: cancelled, payments: grouped, summaries: summaries, asOf: now),
      );
    } catch (e) {
      emit(
        SalesState(
          status: LoadStatus.failure,
          sales: state.sales,
          cancelled: state.cancelled,
          payments: state.payments,
          summaries: state.summaries,
          asOf: state.asOf,
          error: errorText(e),
        ),
      );
      // 429: server aytgan vaqtdan keyin o'zi qayta yuklaydi.
      final wait = retryDelay(e);
      if (wait != null) _retry = Timer(wait, () => isClosed ? null : add(const SalesRefreshed()));
    }
  }

  /// Faqat [ids] shartnomalarini (va to'lovlarini) serverdan qayta o'qib, ro'yxatga qo'yadi.
  /// O'qib bo'lmasa — false (to'liq yuklashga o'tiladi).
  Future<bool> _patch(Set<int> ids, Emitter<SalesState> emit) async {
    final fresh = <int, ({Sale? sale, List<Payment> payments})>{};
    try {
      for (final id in ids) {
        fresh[id] = await _repository.reloadSale(id);
      }
    } catch (_) {
      return false;
    }
    final now = today();
    final payments = {...state.payments};
    final sales = [for (final s in state.sales) if (!ids.contains(s.id)) s];
    final cancelled = [for (final s in state.cancelled) if (!ids.contains(s.id)) s];
    for (final MapEntry(key: id, value: r) in fresh.entries) {
      payments.remove(id);
      if (r.sale == null) continue;
      (r.sale!.isCancelled ? cancelled : sales).add(r.sale!);
      if (r.payments.isNotEmpty) payments[id] = r.payments;
    }
    sales.sort((a, b) => b.saleDate.compareTo(a.saleDate));
    // Kun almashgan bo'lsa kechikishlar hammasida o'zgaradi — hammasi qayta hisoblanadi (tarmoqsiz).
    final sameDay = state.asOf == now;
    final summaries = {
      for (final s in [...sales, ...cancelled])
        s.id!: sameDay && !ids.contains(s.id) && state.summaries[s.id] != null
            ? state.summaries[s.id]!
            : summarizeSale(s, payments[s.id] ?? const [], asOf: now),
    };
    emit(
      SalesState(status: LoadStatus.ready, sales: sales, cancelled: cancelled, payments: payments, summaries: summaries, asOf: now),
    );
    return true;
  }

  @override
  Future<void> close() async {
    _retry?.cancel();
    await _changes?.cancel();
    return super.close();
  }
}

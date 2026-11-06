import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/dates.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/sale.dart';
import '../../domain/logic/insights.dart' as insights;
import '../../domain/logic/installment.dart';
import '../../domain/repositories/sales_repository.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart' show LoadStatus, errorText;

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
    this.payments = const {},
    this.summaries = const {},
    this.asOf,
    this.error,
  });

  /// Oxirgi yuklash xatosi — ekranda banner.
  final String? error;

  final LoadStatus status;
  final List<Sale> sales;
  final Map<int, List<Payment>> payments;

  /// Qarz, grafik va kechikish saqlanmaydi: har yuklashda to'lovlardan hisoblanadi.
  final Map<int, SaleSummary> summaries;
  final DateTime? asOf;

  Sale? saleById(int id) => sales.where((s) => s.id == id).firstOrNull;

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
  List<Object?> get props => [status, sales, payments, summaries, asOf, error];
}

class SalesBloc extends Bloc<SalesEvent, SalesState> {
  SalesBloc(this._repository) : super(const SalesState()) {
    on<SalesStarted>(_onStarted);
    on<SalesRefreshed>(_onRefreshed);
  }

  final SalesRepository _repository;
  StreamSubscription<void>? _changes;

  Future<void> _onStarted(SalesStarted event, Emitter<SalesState> emit) async {
    _changes ??= _repository.changes.listen((_) => add(const SalesRefreshed()));
    await _onRefreshed(const SalesRefreshed(), emit);
  }

  bool _loading = false;
  bool _again = false;

  /// Bir vaqtda faqat bitta yuklash (ketma-ket o'zgarishlar birlashadi).
  Future<void> _onRefreshed(SalesRefreshed event, Emitter<SalesState> emit) async {
    if (event.done != null) _waiters.add(event.done!);
    if (_loading) {
      _again = true;
      return;
    }
    _loading = true;
    try {
      do {
        _again = false;
        await _load(emit);
      } while (_again && !isClosed);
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
    try {
      final now = today();
      final sales = await _repository.getSales();
      final grouped = <int, List<Payment>>{};
      for (final p in await _repository.getPayments()) {
        grouped.putIfAbsent(p.saleId, () => []).add(p);
      }
      final summaries = {for (final s in sales) s.id!: summarizeSale(s, grouped[s.id] ?? const [], asOf: now)};
      emit(SalesState(status: LoadStatus.ready, sales: sales, payments: grouped, summaries: summaries, asOf: now));
    } catch (e) {
      emit(
        SalesState(
          status: LoadStatus.failure,
          sales: state.sales,
          payments: state.payments,
          summaries: state.summaries,
          asOf: state.asOf,
          error: errorText(e),
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}

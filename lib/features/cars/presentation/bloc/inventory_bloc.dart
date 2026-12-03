import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/events/data_changes.dart';
import '../../domain/entities/car.dart';
import '../../domain/repositories/inventory_repository.dart';
import '../../domain/usecases/inventory_usecases.dart';

sealed class InventoryEvent {
  const InventoryEvent();
}

/// Ilova ochilganda: ma'lumot yuklanadi va o'zgarishlarga obuna bo'linadi.
final class InventoryStarted extends InventoryEvent {
  const InventoryStarted();
}

final class InventoryRefreshed extends InventoryEvent {
  const InventoryRefreshed({this.done});

  /// "Pastga tortib yangilash" uchun: yuklash tugaganda yakunlanadi (ma'lumot o'zgarmasa ham).
  final Completer<void>? done;
}

enum LoadStatus { loading, ready, failure }

class InventoryState extends Equatable {
  const InventoryState({this.status = LoadStatus.loading, this.cars = const [], this.error});

  final LoadStatus status;

  /// Oxirgi yuklash xatosi (internet yo'q, server javob bermadi) — ekranda banner.
  final String? error;
  final List<Car> cars;

  List<Car> get stockCars => cars.where((c) => c.inStock).toList();

  List<Car> get soldCars => cars.where((c) => !c.inStock).toList();

  int get stockValue => stockCars.fold(0, (sum, c) => sum + c.price);

  Car? carById(int id) => cars.where((c) => c.id == id).firstOrNull;

  @override
  List<Object?> get props => [status, cars, error];
}

/// Yozuvdan keyin: faqat [change] dagi mashinalar qayta o'qiladi (M-1).
final class InventoryChanged extends InventoryEvent {
  const InventoryChanged(this.change);

  final DataChange change;
}

class InventoryBloc extends Bloc<InventoryEvent, InventoryState> {
  InventoryBloc(this._repository, {DeleteCar? deleteCar})
    : _deleteCar = deleteCar ?? DeleteCar(_repository),
      super(const InventoryState()) {
    on<InventoryStarted>(_onStarted);
    on<InventoryRefreshed>((e, emit) => _run(const DataChange.all(), e.done, emit));
    on<InventoryChanged>((e, emit) => _run(e.change, null, emit));
  }

  final InventoryRepository _repository;
  final DeleteCar _deleteCar;
  StreamSubscription<void>? _changes;
  Timer? _retry;

  Future<void> deleteCar(int carId) => _deleteCar(carId);

  Future<void> _onStarted(InventoryStarted event, Emitter<InventoryState> emit) async {
    _changes ??= _repository.changes.listen((c) => add(InventoryChanged(c)));
    await _run(const DataChange.all(), null, emit);
  }

  bool _loading = false;
  DataChange _pending = DataChange.none;

  /// Bir vaqtda faqat bitta yuklash: ketma-ket o'zgarishlar birlashadi
  /// (server daqiqasiga 100 ta so'rov chegarasi bor).
  Future<void> _run(DataChange change, Completer<void>? done, Emitter<InventoryState> emit) async {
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
        } else if (next.cars.isNotEmpty && !await _patch(next.cars, emit)) {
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

  Future<void> _load(Emitter<InventoryState> emit) async {
    _retry?.cancel();
    try {
      final cars = await _repository.getCars();
      emit(InventoryState(status: LoadStatus.ready, cars: cars));
    } catch (e) {
      emit(InventoryState(status: LoadStatus.failure, cars: state.cars, error: errorText(e)));
      // 429: server aytgan vaqtdan keyin o'zi qayta yuklaydi.
      final wait = retryDelay(e);
      if (wait != null) _retry = Timer(wait, () => isClosed ? null : add(const InventoryRefreshed()));
    }
  }

  /// Faqat [ids] mashinalarini serverdan qayta o'qiydi. O'qib bo'lmasa — false (to'liq yuklashga o'tiladi).
  Future<bool> _patch(Set<int> ids, Emitter<InventoryState> emit) async {
    final fresh = <int, Car?>{};
    try {
      for (final id in ids) {
        fresh[id] = await _repository.reloadCar(id);
      }
    } catch (_) {
      return false;
    }
    final cars = [
      for (final c in state.cars) if (!ids.contains(c.id)) c,
      for (final c in fresh.values) ?c,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    emit(InventoryState(status: LoadStatus.ready, cars: cars));
    return true;
  }

  @override
  Future<void> close() async {
    _retry?.cancel();
    await _changes?.cancel();
    return super.close();
  }
}

/// Xatoni foydalanuvchiga ko'rsatiladigan matnga aylantiradi.
String errorText(Object e) => e is AppFailure ? e.message : 'Ma‘lumotni yuklab bo‘lmadi. Internetni tekshiring';

/// 429 (so'rovlar chegarasi) da qancha kutib qayta yuklash: server aytgan vaqt, 5 soniya – 2 daqiqa.
/// Boshqa xatolarda — null (avtomatik qayta urinilmaydi).
Duration? retryDelay(Object e) {
  final seconds = e is AppFailure ? e.retryAfter : null;
  if (seconds == null) return null;
  return Duration(seconds: seconds.clamp(5, 120));
}

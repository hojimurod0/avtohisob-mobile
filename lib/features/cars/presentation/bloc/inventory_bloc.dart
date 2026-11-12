import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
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

class InventoryBloc extends Bloc<InventoryEvent, InventoryState> {
  InventoryBloc(this._repository, {DeleteCar? deleteCar})
    : _deleteCar = deleteCar ?? DeleteCar(_repository),
      super(const InventoryState()) {
    on<InventoryStarted>(_onStarted);
    on<InventoryRefreshed>(_onRefreshed);
  }

  final InventoryRepository _repository;
  final DeleteCar _deleteCar;
  StreamSubscription<void>? _changes;

  Future<void> deleteCar(int carId) => _deleteCar(carId);

  Future<void> _onStarted(InventoryStarted event, Emitter<InventoryState> emit) async {
    _changes ??= _repository.changes.listen((_) => add(const InventoryRefreshed()));
    await _onRefreshed(const InventoryRefreshed(), emit);
  }

  bool _loading = false;
  bool _again = false;

  /// Bir vaqtda faqat bitta yuklash: ketma-ket o'zgarishlar bitta qayta yuklashga birlashadi
  /// (server daqiqasiga 100 ta so'rov chegarasi bor).
  Future<void> _onRefreshed(InventoryRefreshed event, Emitter<InventoryState> emit) async {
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

  Future<void> _load(Emitter<InventoryState> emit) async {
    try {
      final cars = await _repository.getCars();
      emit(InventoryState(status: LoadStatus.ready, cars: cars));
    } catch (e) {
      emit(InventoryState(status: LoadStatus.failure, cars: state.cars, error: errorText(e)));
    }
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}

/// Xatoni foydalanuvchiga ko'rsatiladigan matnga aylantiradi.
String errorText(Object e) => e is AppFailure ? e.message : 'Ma’lumotni yuklab bo‘lmadi. Internetni tekshiring';

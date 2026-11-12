import 'dart:async';
import 'dart:typed_data';

import 'package:avtohisob/core/error/app_failure.dart';
import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/passport_image_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/photo_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtohisob/features/costs/domain/entities/car_expense.dart';
import 'package:avtohisob/features/costs/domain/entities/overhead.dart';
import 'package:avtohisob/features/costs/domain/repositories/costs_repositories.dart';
import 'package:avtohisob/features/costs/domain/usecases/costs_usecases.dart';
import 'package:get_it/get_it.dart';

/// Xotiradagi soxta ma'lumotlar bazasi: ombor va sotuvlar bitta joyda,
/// chunki sotuv mashina holatini ham o'zgartiradi.
class FakeStore implements InventoryRepository, SalesRepository {
  final cars = <Car>[];
  final sales = <Sale>[];
  final payments = <Payment>[];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  @override
  Stream<void> get changes => _changes.stream;

  /// O'zgarishdan keyin BLoC'larga signal.
  T _notify<T>(T value) {
    _changes.add(null);
    return value;
  }

  Car _withId(Car c, int id, {CarStatus? status}) => c.copyWith(id: id, status: status);

  @override
  Future<List<Car>> getCars() async => List.of(cars);

  @override
  Future<Car?> getCar(int id) async => cars.where((c) => c.id == id).firstOrNull;

  @override
  Future<int> addCar(Car car) async {
    final id = _nextId++;
    cars.add(_withId(car, id));
    return _notify(id);
  }

  @override
  Future<void> updateCar(Car car) async {
    final i = cars.indexWhere((c) => c.id == car.id && c.inStock);
    if (i < 0) throw const AppFailure('Sotilgan mashinani tahrirlab bo‘lmaydi');
    cars[i] = car;
    _notify(null);
  }

  @override
  Future<void> deleteCar(int id) async {
    cars.removeWhere((c) => c.id == id);
    _notify(null);
  }

  @override
  Future<void> updateSellerPassportIds({required int carId, required String number, required String pinfl}) async {
    final i = cars.indexWhere((c) => c.id == carId);
    if (i >= 0) cars[i] = cars[i].copyWith(sellerPassportNumber: number, sellerPassportPinfl: pinfl);
    _notify(null);
  }

  @override
  Future<void> setSellerPassportPhoto({required int carId, required String path, bool back = false}) async {
    final i = cars.indexWhere((c) => c.id == carId);
    if (i >= 0) cars[i] = back ? cars[i].copyWith(sellerPassportPhotoBack: path) : cars[i].copyWith(sellerPassportPhoto: path);
    _notify(null);
  }

  @override
  bool sellerPhotosPending(int carId) => false;

  @override
  Future<bool> passportPhotosPending(int saleId) async => false;

  @override
  Future<List<Sale>> getSales() async => List.of(sales);

  @override
  Future<Sale?> getSale(int id) async => sales.where((s) => s.id == id).firstOrNull;

  @override
  Future<List<Payment>> getPayments() async => List.of(payments);

  @override
  Future<List<Payment>> getPaymentsOf(int saleId) async => payments.where((p) => p.saleId == saleId).toList();

  @override
  Future<int> createSale(Sale sale, Payment? firstPayment) async {
    final i = cars.indexWhere((c) => c.id == sale.carId && c.inStock);
    if (i < 0) throw const AppFailure('Bu mashina allaqachon sotilgan');
    cars[i] = _withId(cars[i], cars[i].id!, status: CarStatus.sold);
    final id = _nextId++;
    sales.add(
      Sale(
        id: id,
        carId: sale.carId,
        buyerName: sale.buyerName,
        buyerPhone: sale.buyerPhone,
        passportPhoto: sale.passportPhoto,
        passportPhotoBack: sale.passportPhotoBack,
        passportNumber: sale.passportNumber,
        passportPinfl: sale.passportPinfl,
        type: sale.type,
        saleDate: sale.saleDate,
        price: sale.price,
        downPayment: sale.downPayment,
        months: sale.months,
        firstDueDate: sale.firstDueDate,
        ratePercent: sale.ratePercent,
        monthlyPayment: sale.monthlyPayment,
        lastPayment: sale.lastPayment,
        financed: sale.financed,
        createdAt: sale.createdAt,
      ),
    );
    if (firstPayment != null) await addPayment(_payment(firstPayment, saleId: id));
    return _notify(id);
  }

  Payment _payment(Payment p, {int? saleId}) =>
      Payment(id: _nextId++, saleId: saleId ?? p.saleId, date: p.date, amount: p.amount, kind: p.kind, method: p.method, note: p.note);

  @override
  Future<String?> addPayment(Payment payment) async {
    final p = payment.id == null ? _payment(payment) : payment;
    payments.add(p);
    _notify(null);
    return p.receiptNumber.isNotEmpty ? p.receiptNumber : 'KVT-000001';
  }

  @override
  Future<void> deletePayment(int id) async {
    payments.removeWhere((p) => p.id == id);
    _notify(null);
  }

  @override
  Future<void> voidPayment({required int id, required String reason, required DateTime at}) async {
    final idx = payments.indexWhere((p) => p.id == id);
    if (idx >= 0) {
      final p = payments[idx];
      payments[idx] = p.copyWithVoid(reason: reason, at: at);
      _notify(null);
    }
  }

  @override
  Future<void> updatePassportIds({required int saleId, required String number, required String pinfl}) async {
    final idx = sales.indexWhere((s) => s.id == saleId);
    if (idx >= 0) {
      sales[idx] = sales[idx].copyWith(passportNumber: number, passportPinfl: pinfl);
      _notify(null);
    }
  }

  @override
  Future<void> setPassportPhoto({required int saleId, required String path, bool back = false}) async {
    final idx = sales.indexWhere((s) => s.id == saleId);
    if (idx >= 0) {
      sales[idx] = back ? sales[idx].copyWith(passportPhotoBack: path) : sales[idx].copyWith(passportPhoto: path);
      _notify(null);
    }
  }

  @override
  Future<void> cancelSale(int saleId) async {
    final sale = sales.firstWhere((s) => s.id == saleId);
    payments.removeWhere((p) => p.saleId == saleId);
    sales.remove(sale);
    final i = cars.indexWhere((c) => c.id == sale.carId);
    cars[i] = _withId(cars[i], cars[i].id!, status: CarStatus.stock);
    _notify(null);
  }
}

class FakePhotos implements PhotoRepository {
  final deleted = <String>[];
  String? next;

  @override
  Future<String?> pick(PhotoSource source) async => next;

  @override
  Future<void> delete(String path) async {
    if (path.isNotEmpty) deleted.add(path);
  }
}

Car testCar({int? id, String model = 'Cobalt', int price = 100000000, String plate = ''}) =>
    Car(id: id, model: model, price: price, plate: plate, createdAt: DateTime(2026, 1, 1));

/// Serverdagi pasport rasmlari: testda tarmoq yo'q — rasm "yo'q" deb qaytadi.
class FakePassportImages implements PassportImageRepository {
  int cleared = 0;
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;

  @override
  int get version => cleared;

  @override
  Future<Uint8List?> load(String path) async => null;

  @override
  void clear() {
    cleared++;
    _changes.add(null);
  }
}


class FakeCosts implements CarExpensesRepository {
  final expenses = <int, List<CarExpense>>{};
  final requested = <int>[];
  final _changes = StreamController<void>.broadcast();
  int _next = 1;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<CarExpense>> getExpenses(int carId, {bool refresh = false}) async {
    requested.add(carId);
    return List.of(expenses[carId] ?? const <CarExpense>[]);
  }

  @override
  Future<void> addExpense({required int carId, required DateTime date, required String title, required int amount}) async {
    (expenses[carId] ??= []).add(CarExpense(id: 'e${_next++}', carId: carId, date: date, title: title, amount: amount));
    _changes.add(null);
  }

  @override
  Future<void> deleteExpense(CarExpense expense) async {
    expenses[expense.carId]?.removeWhere((e) => e.id == expense.id);
    _changes.add(null);
  }
}

class FakeOverheads implements OverheadRepository {
  final List<Overhead> items = [];
  var _next = 1;

  @override
  Future<List<Overhead>> list({bool refresh = false}) async => List.of(items);

  @override
  Future<void> add({required DateTime date, required String category, required String note, required int amount}) async =>
      items.add(Overhead(id: 'o${_next++}', date: date, category: category, note: note, amount: amount));

  @override
  Future<void> delete(String id) async => items.removeWhere((o) => o.id == id);
}

/// Foyda va xarajatlar use case'larini [sl] ga ro'yxatdan o'tkazadi (ekran testlari uchun).
FakeCosts registerFakeCosts(GetIt sl, [FakeCosts? costs]) {
  final c = costs ?? FakeCosts();
  sl
    ..registerSingleton<CarExpensesRepository>(c)
    ..registerSingleton<OverheadRepository>(FakeOverheads())
    ..registerFactory(() => GetCarExpenses(sl()))
    ..registerFactory(() => LoadCarsExpenses(sl()))
    ..registerFactory(() => AddCarExpense(sl()))
    ..registerFactory(() => DeleteCarExpense(sl()))
    ..registerFactory(() => SetPurchasePrice(sl()))
    ..registerFactory(() => GetOverheads(sl()))
    ..registerFactory(() => AddOverhead(sl()))
    ..registerFactory(() => DeleteOverhead(sl()));
  return c;
}


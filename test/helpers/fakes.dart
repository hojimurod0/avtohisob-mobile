import 'dart:async';
import 'dart:typed_data';

import 'package:avtohisob/core/error/app_failure.dart';
import 'package:avtohisob/core/events/data_changes.dart';
import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/cars/domain/entities/car_photo.dart';
import 'package:avtohisob/features/cars/domain/repositories/car_photo_repository.dart';
import 'package:avtohisob/features/cars/domain/usecases/car_photo_usecases.dart';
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
  /// M-1: oxirgi bekor qilishda yuborilgan qaytarish summasi.
  int? lastCancelRefund;
  final cars = <Car>[];
  final sales = <Sale>[];
  final payments = <Payment>[];
  final _changes = StreamController<DataChange>.broadcast();
  int _nextId = 1;

  /// `reloadCar` / `reloadSale` necha marta chaqirilgani va to'liq yuklashlar soni (M-1 testlari uchun).
  int carReloads = 0;
  int saleReloads = 0;
  int fullSalesLoads = 0;
  int fullCarLoads = 0;

  @override
  Stream<DataChange> get changes => _changes.stream;

  /// O'zgarishdan keyin BLoC'larga signal (soxta bazada — to'liq yangilash).
  T _notify<T>(T value) {
    _changes.add(const DataChange.all());
    return value;
  }

  /// Faqat ta'sirlangan obyektlar haqida signal (masofaviy repozitoriylardagidek).
  void notifyScoped(DataChange change) => _changes.add(change);

  Car _withId(Car c, int id, {CarStatus? status}) => c.copyWith(id: id, status: status);

  @override
  Future<List<Car>> getCars() async {
    fullCarLoads++;
    return List.of(cars);
  }

  @override
  Future<Car?> reloadCar(int id) async {
    carReloads++;
    return cars.where((c) => c.id == id).firstOrNull;
  }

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
  Future<List<Sale>> getSales() async {
    fullSalesLoads++;
    return List.of(sales);
  }

  @override
  Future<({Sale? sale, List<Payment> payments})> reloadSale(int id) async {
    saleReloads++;
    return (sale: sales.where((s) => s.id == id).firstOrNull, payments: payments.where((p) => p.saleId == id).toList());
  }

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
  Future<void> cancelSale(int saleId, {int? refundAmount, String reason = 'Sotuv bekor qilindi'}) async {
    lastCancelRefund = refundAmount;
    final sale = sales.firstWhere((s) => s.id == saleId);
    payments.removeWhere((p) => p.saleId == saleId);
    sales.remove(sale);
    final i = cars.indexWhere((c) => c.id == sale.carId);
    cars[i] = _withId(cars[i], cars[i].id!, status: CarStatus.stock);
    _notify(null);
  }

  @override
  Future<String> createPublicLink(int saleId) async => 'token-$saleId';

  @override
  Future<void> revokePublicLink(int saleId) async {}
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


/// Mashina rasmlari: testda tarmoq yo'q — xotirada saqlanadi, rasm baytlari yo'q.
class FakeCarPhotos implements CarPhotoRepository {
  final photos = <int, List<CarPhoto>>{};
  final moved = <int>[];
  var _next = 0;

  @override
  Future<List<CarPhoto>> getPhotos(int carId) async => List.of(photos[carId] ?? const []);

  @override
  Future<CarPhoto> addPhoto(int carId, String filePath) async {
    final list = photos.putIfAbsent(carId, () => []);
    final photo = CarPhoto(id: 'photo-${++_next}', carId: carId, position: list.length);
    list.add(photo);
    return photo;
  }

  @override
  Future<void> deletePhoto(int carId, String photoId) async => photos[carId]?.removeWhere((p) => p.id == photoId);

  @override
  Future<Uint8List?> loadImage(int carId, String photoId) async => null;

  @override
  Future<int> moveLocalPhotos(int carId) async {
    moved.add(carId);
    return 0;
  }
}

FakeCarPhotos registerFakeCarPhotos(GetIt sl, [FakeCarPhotos? photos]) {
  final p = photos ?? FakeCarPhotos();
  sl
    ..registerSingleton<CarPhotoRepository>(p)
    ..registerFactory(() => GetCarPhotos(sl()))
    ..registerFactory(() => AddCarPhoto(sl(), sl()))
    ..registerFactory(() => DeleteCarPhoto(sl()))
    ..registerFactory(() => LoadCarPhotoImage(sl()))
    ..registerFactory(() => MoveLocalCarPhotos(sl()));
  return p;
}

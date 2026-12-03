import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/car.dart';
import '../../domain/repositories/inventory_repository.dart';
import '../../../../core/events/data_changes.dart';
import '../datasources/inventory_remote_data_source.dart';
import '../models/car_dto.dart';
import '../legacy_seller_note.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/api_guard.dart';
import '../../../../core/network/json_parsers.dart';

/// Mashinalar va xarajatlar — backend API orqali.
class RemoteInventoryRepository implements InventoryRepository {
  RemoteInventoryRepository({required InventoryRemoteDataSource remote, required DataChanges changes})
    : _remote = remote,
      _changes = changes,
      _carsLoad = SharedLoad(changes);

  final InventoryRemoteDataSource _remote;
  final DataChanges _changes;

  /// Ro'yxatni bir vaqtda bir necha joy so'rasa — serverga bitta so'rov ketadi.
  final SharedLoad<List<Car>> _carsLoad;

  List<Car> _lastCars = const [];

  @override
  Stream<DataChange> get changes => _changes.stream;

  /// "Kimdan olindi" endi serverda (`seller_name`/`seller_phone`). Bu yerda — v1.6.0 gacha shu telefonda
  /// saqlangan eski yozuvlar: ko'rsatishda zaxira sifatida o'qiladi va bir marta serverga ko'chiriladi.
  /// Kalit — mashinaning server UUID si. Eski `car_seller_notes` ilova ichidagi vaqtinchalik raqam bilan
  /// saqlangan edi (qayta ochilganda boshqa mashinaga tushardi) — u o'qilmaydi.
  static const _sellerKey = 'car_seller_notes_v2';
  static const _staleSellerKey = 'car_seller_notes';

  Future<Map<String, String>> _sellerNotes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_staleSellerKey)) await prefs.remove(_staleSellerKey);
      final raw = prefs.getString(_sellerKey);
      return raw == null ? {} : Map<String, String>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  /// Yozuvlar ketma-ket o'chiriladi: bir vaqtda bir nechta o'chirish bir-birining natijasini yozib yubormasin.
  Future<void> _sellerWrites = Future.value();

  /// Shu ishga tushishda serverga ko'chirishga urinilgan mashinalar (har biri bir marta, har yangilanishda emas).
  final Set<int> _sellerSyncTried = {};

  Future<void> _forgetSellerNote(int id) => _sellerWrites = _sellerWrites
      .then((_) async {
        final all = await _sellerNotes();
        if (all.remove(IdRegistry.toUuid(id)) == null) return;
        await (await SharedPreferences.getInstance()).setString(_sellerKey, jsonEncode(all));
      })
      .catchError((_) {});

  /// Telefonda qolgan, serverda hali yo'q sotuvchilarni fonda serverga yozadi.
  void _uploadLocalSellers(List<CarDto> dtos, Map<String, String> notes) {
    for (final d in dtos) {
      final local = notes[IdRegistry.toUuid(d.id)];
      if (local == null) continue;
      if (d.hasSeller) {
        _forgetSellerNote(d.id);
        continue;
      }
      if (!_sellerSyncTried.add(d.id)) continue;
      final seller = parseLegacySellerNote(local);
      _remote
          .updateCarSeller(d.id, name: seller.name, phone: apiPhone(seller.phone) ?? '')
          .then(
            (_) => _forgetSellerNote(d.id),
            onError: (Object e) {
              // Server ma'lumotni rad etsa (noto'g'ri qiymat, mashina yo'q) — qayta urinishdan foyda yo'q.
              // Internet xatosida esa keyingi ishga tushishda yana uriniladi.
              if (e is ValidationException || e is NotFoundException || e is ForbiddenException) _forgetSellerNote(d.id);
            },
          );
    }
  }

  /// Serverda sotuvchi hali yo'q bo'lsa — telefonda qolgan eski yozuv ko'rsatiladi (serverga ko'chguncha).
  Car _withLocalSeller(Car car, Map<String, String> notes) {
    final local = notes[IdRegistry.toUuid(car.id)];
    if (car.hasSeller || local == null) return car;
    final seller = parseLegacySellerNote(local);
    return car.copyWith(sellerName: seller.name, sellerPhone: seller.phone);
  }

  @override
  Future<List<Car>> getCars() => _carsLoad.run(_loadCars);

  Future<List<Car>> _loadCars() async {
    try {
      return await guardApi(() async {
        final dtos = await _remote.getCars();
        final notes = await _sellerNotes();
        final cars = dtos.map((d) => _withLocalSeller(d.toEntity(), notes)).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        if (notes.isNotEmpty) _uploadLocalSellers(dtos, notes);
        _lastCars = cars;
        return cars;
      });
    } catch (e) {
      // 429 da eski ro'yxat jim qaytarilmaydi: ekranda "so'rovlar juda ko'p" va keyinroq o'zi qayta yuklanadi.
      if (_lastCars.isNotEmpty && !isRateLimited(e)) return _lastCars;
      rethrow;
    }
  }

  @override
  Future<Car?> getCar(int id) async {
    try {
      final car = _withLocalSeller((await _remote.getCar(id)).toEntity(), await _sellerNotes());
      // Serverdagi holat ro'yxatdagidan farq qilsa (masalan, webda sotilgan) — ro'yxatlar yangilansin.
      final cached = _lastCars.where((c) => c.id == id).firstOrNull;
      if (cached != null && cached.status != car.status) _changes.notify();
      return car;
    } catch (_) {
      return _lastCars.where((c) => c.id == id).firstOrNull;
    }
  }

  @override
  Future<Car?> reloadCar(int id) => guardApi(() async {
    final CarDto dto;
    try {
      dto = await _remote.getCar(id);
    } on NotFoundException {
      _lastCars = [for (final c in _lastCars) if (c.id != id) c];
      return null;
    }
    final car = _withLocalSeller(dto.toEntity(), await _sellerNotes());
    _lastCars = [car, for (final c in _lastCars) if (c.id != id) c]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return car;
  });

  @override
  Future<int> addCar(Car car) => guardApi(() async {
    final created = await _remote.createCar(CarRequestDto.fromEntity(car));
    await _uploadSellerPassport(created.id, car);
    _changes.notify(DataChange.car(created.id));
    return created.id;
  });

  @override
  Future<void> updateCar(Car car) => guardApi(() async {
    await _remote.updateCar(car.id!, CarRequestDto.fromEntity(car));
    await _forgetSellerNote(car.id!);
    await _uploadSellerPassport(car.id!, car);
    _changes.notify(DataChange.car(car.id!));
  });

  /// Oxirgi saqlashda pasport rasmi yuklanmagan mashinalar.
  final Set<int> _photosPending = {};

  @override
  bool sellerPhotosPending(int carId) => _photosPending.contains(carId);

  /// Telefonda yangi olingan pasport rasmlari serverga yuklanadi (serverdagi manzillar qayta yuborilmaydi).
  /// Yuklash o'xshamasa ham mashina saqlangan bo'ladi — rasmni mashina sahifasidan qayta yuklash mumkin.
  Future<void> _uploadSellerPassport(int carId, Car car) async {
    _photosPending.remove(carId);
    for (final (path, back) in [(car.sellerPassportPhoto, false), (car.sellerPassportPhotoBack, true)]) {
      if (!_isLocalFile(path)) continue;
      try {
        await _remote.uploadSellerPassportPhoto(carId, path, back: back).timeout(const Duration(seconds: 40));
      } catch (_) {
        // Internet yo'q yoki server hali qabul qilmaydi.
        _photosPending.add(carId);
      }
    }
  }

  @override
  Future<void> updateSellerPassportIds({required int carId, required String number, required String pinfl}) => guardApi(() async {
    await _remote.updateSellerPassport(carId, number: number, pinfl: pinfl);
    _changes.notify(DataChange.car(carId));
  });

  @override
  Future<void> setSellerPassportPhoto({required int carId, required String path, bool back = false}) => guardApi(() async {
    try {
      await _remote.uploadSellerPassportPhoto(carId, path, back: back).timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw const AppFailure('Rasm yuklanmadi: internet juda sekin. Qayta urinib ko‘ring');
    }
    _changes.notify(DataChange.car(carId));
  });

  /// Serverdan kelgan manzil: to'liq URL, `/uploads/...` yoki API yo'li (`/api/...`, `/cars/...`).
  static bool _isLocalFile(String path) => path.isNotEmpty && !const ['http', '/uploads', '/api/', '/cars/'].any(path.startsWith);

  @override
  Future<void> deleteCar(int id) => guardApi(() async {
    try {
      await _remote.deleteCar(id);
    } on NotFoundException catch (_) {
      // Serverda allaqachon yo'q bo'lsa (404), o'chirilgan hisoblanadi
    }
    _changes.notify(DataChange.car(id));
  });
}

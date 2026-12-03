import 'dart:math';

import '../../../../core/error/app_failure.dart';
import '../../../../core/utils/dates.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/sale.dart';
import '../../domain/repositories/sales_repository.dart';
import '../../../../core/events/data_changes.dart';
import '../datasources/sales_remote_data_source.dart';
import '../../../../core/network/json_parsers.dart';
import '../models/sale_dto.dart';
import 'passport_photo_store.dart';
import '../../../../core/network/api_guard.dart';
import '../../../../core/network/api_exceptions.dart';

/// Sotuvlar va to'lovlar — backend API orqali.
class RemoteSalesRepository implements SalesRepository {
  RemoteSalesRepository({
    required SalesRemoteDataSource remote,
    required DataChanges changes,
    PassportPhotoStore? passports,
    String? Function()? deviceToken,
  }) : _remote = remote,
       _deviceToken = deviceToken,
       _changes = changes,
       _passports = passports ?? PassportPhotoStore(),
       _salesLoad = SharedLoad(changes),
       _paymentsLoad = SharedLoad(changes);

  final SalesRemoteDataSource _remote;

  /// To'lovni kiritgan telefonning FCM tokeni (`X-Device-Token`): serverda shu telefonga push yuborilmaydi.
  final String? Function()? _deviceToken;
  final DataChanges _changes;
  final PassportPhotoStore _passports;

  /// Ro'yxatlarni bir vaqtda bir necha joy so'rasa — serverga bitta so'rov ketadi.
  final SharedLoad<List<Sale>> _salesLoad;
  final SharedLoad<List<Payment>> _paymentsLoad;

  /// Bekor qilingan shartnomalar ro'yxatda ko'rinmaydi (mashina omborga qaytgan).
  Set<int> _cancelled = const {};
  List<Sale> _lastSales = const [];
  List<Payment> _lastPayments = const [];

  @override
  Stream<DataChange> get changes => _changes.stream;

  @override
  Future<List<Sale>> getSales() => _salesLoad.run(_loadSales);

  Future<List<Sale>> _loadSales() async {
    try {
      return await guardApi(() async {
        final all = await _remote.getSales();
        _cancelled = {
          for (final s in all)
            if (s.isCancelled) s.id,
        };
        final local = await _passports.all();
        final active = all.where((s) => !s.isCancelled).toList();
        final sales = active.map((s) => _withLocalPassport(s.toEntity(), local)).toList()..sort((a, b) => b.saleDate.compareTo(a.saleDate));
        _lastSales = sales;
        // Serverga hali yetib bormagan rasmlar orqa fonda qayta yuboriladi (masalan, backend yangilangach).
        _retryUploads(active, local);
        return sales;
      });
    } catch (e) {
      // 429 da eski ro'yxat jim qaytarilmaydi: ekranda "so'rovlar juda ko'p" va keyinroq o'zi qayta yuklanadi.
      if (_lastSales.isNotEmpty && !isRateLimited(e)) return _lastSales;
      rethrow;
    }
  }

  @override
  Future<Sale?> getSale(int id) async {
    try {
      final dto = await _remote.getSale(id);
      return dto.isCancelled ? null : _withLocalPassport(dto.toEntity(), await _passports.all());
    } catch (_) {
      return _lastSales.where((s) => s.id == id).firstOrNull;
    }
  }

  /// Hamma to'lovlar bitta so'rovda (sahifalab), bekor qilingan shartnomalarniki tashlanadi.
  @override
  Future<List<Payment>> getPayments() => _paymentsLoad.run(_loadPayments);

  Future<List<Payment>> _loadPayments() async {
    try {
      return await guardApi(() async {
        final to = today().add(const Duration(days: 1));
        final list = await _remote.getAllPayments(from: '2000-01-01', to: apiDate(to));
        final payments = list.where((p) => !_cancelled.contains(p.saleId)).map((p) => p.toEntity()).toList();
        _lastPayments = payments;
        _rememberPayments(payments);
        return payments;
      });
    } catch (e) {
      if (_lastPayments.isNotEmpty && !isRateLimited(e)) return _lastPayments;
      rethrow;
    }
  }

  @override
  Future<List<Payment>> getPaymentsOf(int saleId) => guardApi(() async {
    final payments = (await _remote.getPayments(saleId)).map((p) => p.toEntity()).toList();
    _rememberPayments(payments);
    return payments;
  });

  /// To'lov → shartnoma: to'lov bekor qilinganda faqat o'sha shartnoma qayta o'qilsin.
  final Map<int, int> _paymentSale = {};

  void _rememberPayments(List<Payment> payments) {
    for (final p in payments) {
      if (p.id != null) _paymentSale[p.id!] = p.saleId;
    }
  }

  @override
  Future<({Sale? sale, List<Payment> payments})> reloadSale(int id) => guardApi(() async {
    const gone = (sale: null, payments: <Payment>[]);
    final SaleDto dto;
    try {
      dto = await _remote.getSale(id);
    } on NotFoundException {
      _lastSales = [for (final s in _lastSales) if (s.id != id) s];
      return gone;
    }
    if (dto.isCancelled) {
      _cancelled = {..._cancelled, id};
      _lastSales = [for (final s in _lastSales) if (s.id != id) s];
      return gone;
    }
    final sale = _withLocalPassport(dto.toEntity(), await _passports.all());
    final payments = (await _remote.getPayments(id)).map((p) => p.toEntity()).toList();
    _rememberPayments(payments);
    _lastSales = [sale, for (final s in _lastSales) if (s.id != id) s]..sort((a, b) => b.saleDate.compareTo(a.saleDate));
    return (sale: sale, payments: payments);
  });

  /// Server sotuv bilan birga boshlang'ich (yoki naqd) to'lovni o'zi yozadi,
  /// shuning uchun [firstPayment] alohida yuborilmaydi.
  @override
  Future<int> createSale(Sale sale, Payment? firstPayment) => guardApi(() async {
    try {
      final created = await _remote.createSale(SaleRequestDto.fromEntity(sale));
      return await _afterCreate(created.id, sale);
    } on NetworkException {
      // Javob kelmadi, lekin server sotuvni yozgan bo'lishi mumkin: qayta bosganda 409 chiqmasin.
      final written = await _findSale(sale);
      if (written == null) rethrow;
      return await _afterCreate(written.id, sale);
    } on ConflictException {
      // 409: mashina sotilgan — oldingi (javobi kelmagan) urinishda shu xaridorga sotilgan bo'lsa, bu muvaffaqiyat.
      final written = await _findSale(sale);
      if (written != null) return await _afterCreate(written.id, sale);
      // Boshqa joyda (web yoki boshqa telefon) sotilgan — ro'yxatlar serverdan to'liq yangilansin.
      _changes.notify();
      rethrow;
    }
  });

  Future<int> _afterCreate(int saleId, Sale sale) async {
    if (sale.passportPhoto.isNotEmpty) await _savePassport(saleId, sale.passportPhoto);
    if (sale.passportPhotoBack.isNotEmpty) await _savePassport(saleId, sale.passportPhotoBack, back: true);
    // Yangi shartnoma va mashina holati ("sotilgan") — faqat shu ikkisi qayta o'qiladi.
    _changes.notify(DataChange(sales: {saleId}, cars: {sale.carId}));
    return saleId;
  }

  /// Shu mashinaning shu xaridorga qilingan faol sotuvi (tekshirib bo'lmasa — null).
  Future<SaleDto?> _findSale(Sale sale) async {
    try {
      final buyer = sale.buyerName.trim().toLowerCase();
      return (await _remote.getSales())
          .where((s) => !s.isCancelled && (s.carId ?? s.car?.id) == sale.carId && s.buyerName.trim().toLowerCase() == buyer)
          .firstOrNull;
    } on ApiException {
      return null;
    }
  }

  /// Javobi kelmay qolgan (internet uzilgan, vaqt tugagan) to'lovlar: imzo → kalit va oldingi to'lovlar.
  /// Shu to'lov qayta yuborilganda avval serverda yozilgan-yozilmagani tekshiriladi.
  final Map<String, ({String key, Set<int> before})> _uncertain = {};

  /// To'lov ikki marta yozilmasligi uchun:
  /// - har urinishga `Idempotency-Key` beriladi, qayta urinishda o'sha kalit ishlatiladi;
  /// - javob kelmasa, serverdagi to'lovlar tekshiriladi: yozilgan bo'lsa — muvaffaqiyat;
  /// - aniqlab bo'lmasa, keyingi bosishda avval tekshiriladi, keyin yuboriladi.
  @override
  Future<String?> addPayment(Payment payment) => guardApi(() async {
    final dto = PaymentRequestDto.fromEntity(payment);
    final signature = '${payment.saleId}|${dto.amount}|${dto.date}|${dto.method}';
    final pending = _uncertain[signature];
    final before = pending?.before ?? await _paymentIds(payment.saleId);
    if (pending != null) {
      final found = await _findWritten(payment, before);
      if (found != null) return _confirmed(signature, found);
    }
    final key = pending?.key ?? _newKey();
    try {
      final receipt = await _remote.addPayment(payment.saleId, dto, idempotencyKey: key, deviceToken: _deviceToken?.call());
      _uncertain.remove(signature);
      _changes.notify(DataChange.sale(payment.saleId));
      return receipt;
    } on NetworkException {
      final found = await _findWritten(payment, before);
      if (found != null) return _confirmed(signature, found);
      _uncertain[signature] = (key: key, before: before);
      throw const AppFailure('To‘lov saqlanganini tekshirib bo‘lmadi. Internet tiklangach qayta bosing — takror yozilmaydi');
    }
  });

  Future<Set<int>> _paymentIds(int saleId) async => {for (final p in await _remote.getPayments(saleId)) p.id};

  /// [before] da bo'lmagan, shu summa va sanadagi bekor qilinmagan to'lov (topilmasa yoki tekshirib bo'lmasa — null).
  Future<PaymentDto?> _findWritten(Payment payment, Set<int> before) async {
    try {
      final day = dateOnly(payment.date);
      return (await _remote.getPayments(
        payment.saleId,
      )).where((p) => !before.contains(p.id) && !p.isVoided && p.amount == payment.amount && dateOnly(p.date) == day).firstOrNull;
    } on ApiException {
      return null;
    }
  }

  String? _confirmed(String signature, PaymentDto written) {
    _uncertain.remove(signature);
    _changes.notify(DataChange.sale(written.saleId));
    return written.receiptNumber.isEmpty ? null : written.receiptNumber;
  }

  static final _random = Random.secure();

  /// UUID v4 (`Idempotency-Key` uchun).
  static String _newKey() {
    final b = List<int>.generate(16, (_) => _random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// Serverda to'lov o'chirilmaydi — bekor qilinadi (tarixda qoladi).
  @override
  Future<void> deletePayment(int id) => voidPayment(id: id, reason: 'To‘lov bekor qilindi', at: DateTime.now());

  @override
  Future<void> voidPayment({required int id, required String reason, required DateTime at}) => guardApi(() async {
    await _remote.voidPayment(id, reason: reason);
    final saleId = _paymentSale[id];
    _changes.notify(saleId == null ? const DataChange.all() : DataChange.sale(saleId));
  });

  @override
  Future<void> updatePassportIds({required int saleId, required String number, required String pinfl}) => guardApi(() async {
    await _remote.updatePassport(saleId, number: number, pinfl: pinfl);
    _changes.notify(DataChange.sale(saleId));
  });

  @override
  Future<void> setPassportPhoto({required int saleId, required String path, bool back = false}) async {
    await _savePassport(saleId, path, back: back);
    _changes.notify(DataChange.sale(saleId));
  }

  /// Rasm avval telefonda saqlanadi (doim ko'rinadi), keyin serverga yuklanadi — webda ham ko'rinsin.
  /// Yuklash o'xshamasa (internet yo'q, server hali qabul qilmaydi) sotuv baribir saqlangan bo'ladi.
  Future<void> _savePassport(int saleId, String path, {bool back = false}) async {
    await _passports.save(saleId, path, back: back);
    await _upload(saleId, path, back: back);
  }

  Future<bool> _upload(int saleId, String path, {required bool back}) async {
    try {
      await _remote.uploadPassportPhoto(saleId, path, back: back).timeout(const Duration(seconds: 40));
      await _passports.markUploaded(saleId, back: back);
      return true;
    } catch (_) {
      // Rasm telefonda qoladi; keyingi yuklashda qayta yuboriladi.
      return false;
    }
  }

  /// Bir seansda har bir rasm bir marta qayta uriniladi.
  final Set<String> _retried = {};

  void _retryUploads(List<SaleDto> sales, Map<String, String> local) {
    Future<void>(() async {
      for (final s in sales) {
        for (final back in const [false, true]) {
          final path = back ? PassportPhotoStore.backOf(local, s.id) : PassportPhotoStore.frontOf(local, s.id);
          final onServer = back ? s.passportPhotoBack : s.passportPhoto;
          final key = '${s.id}:$back';
          if (path.isEmpty || onServer.isNotEmpty || _retried.contains(key)) continue;
          if (await _passports.isUploaded(s.id, back: back)) continue;
          _retried.add(key);
          if (!await _upload(s.id, path, back: back)) return; // server hali qabul qilmaydi — keyinroq
        }
      }
    });
  }

  /// Telefondagi nusxa bo'lsa — u ishlatiladi (tezroq, internetsiz ham ochiladi).
  static Sale _withLocalPassport(Sale sale, Map<String, String> local) {
    final front = PassportPhotoStore.frontOf(local, sale.id!);
    final back = PassportPhotoStore.backOf(local, sale.id!);
    if (front.isEmpty && back.isEmpty) return sale;
    return sale.copyWith(passportPhoto: front.isEmpty ? null : front, passportPhotoBack: back.isEmpty ? null : back);
  }

  @override
  Future<bool> passportPhotosPending(int saleId) async {
    final local = await _passports.pathsFor(saleId);
    return (local.front.isNotEmpty && !await _passports.isUploaded(saleId)) ||
        (local.back.isNotEmpty && !await _passports.isUploaded(saleId, back: true));
  }

  @override
  Future<void> cancelSale(int saleId) => guardApi(() async {
    await _remote.cancelSale(saleId, reason: 'Sotuv bekor qilindi');
    _changes.notify();
  });

  // Havola o'zgarsa sotuvlar qayta yuklanadi — shartnoma qayta ochilganda ham to'g'ri token ko'rinadi.
  @override
  Future<String> createPublicLink(int saleId) => guardApi(() async {
    final token = await _remote.createPublicLink(saleId);
    if (token.isEmpty) throw const AppFailure('Server havola qaytarmadi. Qayta urinib ko‘ring');
    _changes.notify(DataChange.sale(saleId));
    return token;
  });

  @override
  Future<void> revokePublicLink(int saleId) => guardApi(() async {
    await _remote.revokePublicLink(saleId);
    _changes.notify(DataChange.sale(saleId));
  });
}

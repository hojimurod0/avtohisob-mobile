import '../logic/passport_validation.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../entities/payment.dart';
import '../entities/sale.dart';
import '../logic/installment.dart';
import '../../../cars/domain/repositories/inventory_repository.dart';
import '../repositories/photo_repository.dart';
import '../repositories/sales_repository.dart';

/// Sotish oynasida kiritilgan ma'lumotlar.
class SaleDraft {
  const SaleDraft({
    required this.carId,
    required this.buyerName,
    this.buyerPhone = '',
    this.passportPhoto = '',
    this.passportPhotoBack = '',
    this.passportNumber = '',
    this.passportPinfl = '',
    required this.type,
    required this.saleDate,
    required this.price,
    this.downPayment = 0,
    this.actualDownPayment,
    this.months = 0,
    this.firstDueDate,
    this.method = PaymentMethod.cash,
    this.currency = 'UZS',
  });

  final int carId;
  final String buyerName;
  final String buyerPhone;
  final String passportPhoto;
  final String passportPhotoBack;
  final String passportNumber;
  final String passportPinfl;
  final SaleType type;
  final DateTime saleDate;
  final int price;
  final int downPayment;
  final int? actualDownPayment;
  final int months;

  /// Birinchi oylik to'lov sanasi. Null bo'lsa, sotuvdan bir oy keyin.
  final DateTime? firstDueDate;
  final PaymentMethod method;
  final String currency;

  DateTime get firstDue => dateOnly(firstDueDate ?? addMonths(dateOnly(saleDate), 1));
}

class SellCar {
  const SellCar(this._inventory, this._sales);

  static const maxMonths = 120;
  static const maxFirstDueMonths = 3;

  final InventoryRepository _inventory;
  final SalesRepository _sales;

  /// Xaridor ismi: bo'sh bo'lmasin va kamida 3 ta harf (server ham qisqa ismni qabul qilmaydi).
  static String? validateBuyer(String name) {
    final n = name.trim();
    if (n.isEmpty) return 'Xaridor ismini kiriting';
    // Faqat harflar sanaladi (lotin, kirill, o‘/g‘ belgilari bilan).
    final letters = RegExp(r'\p{L}', unicode: true).allMatches(n).length;
    if (letters < 3) return 'Xaridor ismini to‘liq kiriting (kamida 3 ta harf)';
    return null;
  }

  static String? validateTerms(SaleDraft d) {
    if (d.price <= 0) return 'Sotuv narxini kiriting';
    if (dateOnly(d.saleDate).isAfter(today())) return 'Sotuv sanasi kelajakda bo‘lishi mumkin emas';
    if (d.type == SaleType.cash) return null;
    if (d.downPayment < 0 || d.downPayment >= d.price) return 'Boshlang‘ich to‘lov sotuv narxidan kam bo‘lishi kerak';
    if (d.actualDownPayment != null && (d.actualDownPayment! < 0 || d.actualDownPayment! > d.downPayment)) {
      return 'Amalda olingan boshlang‘ich to‘lov kelishilgandan ko‘p bo‘lishi mumkin emas';
    }
    if (d.months < 1 || d.months > maxMonths) return 'Muddat 1 oydan $maxMonths oygacha bo‘lishi kerak';
    final sale = dateOnly(d.saleDate);
    if (!d.firstDue.isAfter(sale)) return 'Birinchi to‘lov sanasi sotuv kunidan keyin bo‘lishi kerak';
    if (d.firstDue.isAfter(addMonths(sale, maxFirstDueMonths))) {
      return 'Birinchi to‘lov sotuvdan $maxFirstDueMonths oy ichida bo‘lishi kerak';
    }
    return null;
  }

  Future<int> call(SaleDraft d) async {
    final car = await _inventory.getCar(d.carId);
    if (car == null || !car.inStock) throw const AppFailure('Bu mashina allaqachon sotilgan');
    final error =
        validateBuyer(d.buyerName) ??
        validateDocNumber(d.passportNumber.trim().toUpperCase()) ??
        validatePinfl(d.passportPinfl.trim()) ??
        validateTerms(d);
    if (error != null) throw AppFailure(error);

    final date = dateOnly(d.saleDate);
    final now = today();
    final Sale sale;
    final Payment? first;
    if (d.type == SaleType.cash) {
      sale = Sale(
        carId: d.carId,
        buyerName: d.buyerName.trim(),
        buyerPhone: d.buyerPhone.trim(),
        passportPhoto: d.passportPhoto,
        passportPhotoBack: d.passportPhotoBack,
        passportNumber: d.passportNumber.trim().toUpperCase(),
        passportPinfl: d.passportPinfl.trim(),
        type: SaleType.cash,
        saleDate: date,
        price: d.price,
        downPayment: d.price,
        currency: d.currency,
        createdAt: now,
      );
      first = Payment(
        saleId: 0,
        date: date,
        amount: d.price,
        kind: PaymentKind.cash,
        method: d.method,
        currency: d.currency,
        receiptNumber: 'KVT-${DateTime.now().millisecondsSinceEpoch % 1000000}',
      );
    } else {
      final plan = calculatePlan(price: d.price, downPayment: d.downPayment, months: d.months, ratePercent: 0);
      sale = Sale(
        carId: d.carId,
        buyerName: d.buyerName.trim(),
        buyerPhone: d.buyerPhone.trim(),
        passportPhoto: d.passportPhoto,
        passportPhotoBack: d.passportPhotoBack,
        passportNumber: d.passportNumber.trim().toUpperCase(),
        passportPinfl: d.passportPinfl.trim(),
        type: SaleType.plan,
        saleDate: date,
        price: d.price,
        downPayment: d.downPayment,
        actualDownPayment: d.actualDownPayment,
        months: d.months,
        firstDueDate: d.firstDue,
        monthlyPayment: plan.monthly,
        lastPayment: plan.lastMonthly,
        financed: plan.financed,
        currency: d.currency,
        createdAt: now,
      );
      final downReceived = d.actualDownPayment ?? d.downPayment;
      first = downReceived > 0
          ? Payment(
              saleId: 0,
              date: date,
              amount: downReceived,
              kind: PaymentKind.down,
              method: d.method,
              currency: d.currency,
              receiptNumber: 'KVT-${DateTime.now().millisecondsSinceEpoch % 1000000}',
            )
          : null;
    }
    return _sales.createSale(sale, first);
  }
}

class AddPayment {
  const AddPayment(this._sales);

  final SalesRepository _sales;

  Future<String> call({
    required int saleId,
    required int amount,
    required DateTime date,
    PaymentMethod method = PaymentMethod.cash,
    String note = '',
    String currency = 'UZS',
    double exchangeRate = 1.0,
    int? contractAmount,
    String? receiptNumber,
  }) async {
    final sale = await _sales.getSale(saleId);
    if (sale == null) throw const AppFailure('Shartnoma topilmadi');
    final summary = summarizeSale(sale, await _sales.getPaymentsOf(saleId));
    if (summary.isClosed) throw const AppFailure('Bu shartnoma to‘liq yopilgan');
    if (amount <= 0) throw const AppFailure('To‘lov summasini kiriting');

    final effective = contractAmount ?? amount;
    if (effective > summary.remaining) {
      throw AppFailure('Summa qarzdan ko‘p. Qoldiq: ${formatMoney(summary.remaining)}');
    }
    final day = dateOnly(date);
    if (day.isBefore(sale.saleDate)) throw const AppFailure('To‘lov sanasi sotuv sanasidan oldin bo‘lmaydi');
    if (day.isAfter(today())) throw const AppFailure('To‘lov sanasi kelajakda bo‘lishi mumkin emas');

    final receipt = receiptNumber ?? 'KVT-${DateTime.now().millisecondsSinceEpoch % 1000000}';
    final serverReceipt = await _sales.addPayment(
      Payment(
        saleId: saleId,
        date: day,
        amount: amount,
        kind: PaymentKind.installment,
        method: method,
        note: note.trim(),
        currency: currency,
        exchangeRate: exchangeRate,
        contractAmount: contractAmount,
        receiptNumber: receipt,
      ),
    );
    return serverReceipt ?? receipt;
  }
}

class VoidPayment {
  const VoidPayment(this._sales);

  final SalesRepository _sales;

  Future<void> call({required Payment payment, required String reason, String voidedBy = 'Diller'}) async {
    if (payment.id == null) return;
    if (payment.kind == PaymentKind.down) {
      throw const AppFailure('Boshlang‘ich to‘lovni bekor qilib bo‘lmaydi. Kerak bo‘lsa sotuvni bekor qiling');
    }
    final cleanReason = reason.trim().isEmpty ? 'Xato to‘lov bekor qilindi' : reason.trim();
    await _sales.voidPayment(id: payment.id!, reason: '$cleanReason (xodim: $voidedBy)', at: DateTime.now());
  }
}

/// Sotilgan mashina mijozining pasport rasmini qo'shadi yoki almashtiradi.
class AttachPassportPhoto {
  const AttachPassportPhoto(this._sales, this._photos);

  final SalesRepository _sales;
  final PhotoRepository _photos;

  /// Foydalanuvchi rasm olmasa false. [back] — orqa tomoni.
  Future<bool> call({required int saleId, required PhotoSource source, bool back = false}) async {
    final path = await _photos.pick(source);
    if (path == null) return false;
    await _sales.setPassportPhoto(saleId: saleId, path: path, back: back);
    return true;
  }
}

/// Shartnomada ID-karta raqami va JShShIR ni tahrirlash (ikkalasi ixtiyoriy, lekin to'g'ri bo'lishi kerak).
class UpdatePassportIds {
  const UpdatePassportIds(this._sales);

  final SalesRepository _sales;

  Future<void> call({required int saleId, required String number, required String pinfl}) async {
    final n = number.replaceAll(RegExp(r'\s'), '').toUpperCase();
    final p = pinfl.trim();
    final error = validateDocNumber(n) ?? validatePinfl(p);
    if (error != null) throw AppFailure(error);
    await _sales.updatePassportIds(saleId: saleId, number: n, pinfl: p);
  }
}

class DeletePayment {
  const DeletePayment(this._sales);

  final SalesRepository _sales;

  Future<void> call(Payment payment, {String reason = 'To‘lov bekor qilindi'}) async {
    if (!payment.isDeletable || payment.id == null) {
      throw const AppFailure('Boshlang‘ich to‘lovni o‘chirib bo‘lmaydi. Kerak bo‘lsa sotuvni bekor qiling');
    }
    await _sales.voidPayment(id: payment.id!, reason: reason, at: DateTime.now());
  }
}

class CancelSale {
  const CancelSale(this._sales, this._photos);

  final SalesRepository _sales;
  final PhotoRepository _photos;

  Future<void> call(int saleId, {int? refundAmount, String reason = 'Sotuv bekor qilindi'}) async {
    final sale = await _sales.getSale(saleId);
    if (sale == null) return;
    // Avvalgi sotuv — tuzatish (O-1): qaytarish summasi yuborilmaydi.
    await _sales.cancelSale(saleId, refundAmount: sale.isLegacy ? null : refundAmount, reason: reason);
    await _photos.delete(sale.passportPhoto);
    await _photos.delete(sale.passportPhotoBack);
  }
}

/// Mijozga ochiq qarz havolasi: yaratish (bor bo'lsa — o'sha) va bekor qilish.
class PublicDebtLink {
  const PublicDebtLink(this._sales);

  final SalesRepository _sales;

  Future<String> create(int saleId) => _sales.createPublicLink(saleId);

  Future<void> revoke(int saleId) => _sales.revokePublicLink(saleId);
}

/// Sotilgan shartnomaning pasport rasmi serverga yetib bormaganmi (telefonda qolgan, keyin qayta yuboriladi).
class PassportPhotosPending {
  const PassportPhotosPending(this._sales);

  final SalesRepository _sales;

  Future<bool> call(int saleId) async {
    try {
      return await _sales.passportPhotosPending(saleId);
    } catch (_) {
      return false;
    }
  }
}

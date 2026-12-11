import '../../../../core/events/data_changes.dart';
import '../entities/payment.dart';
import '../entities/sale.dart';

/// Sotuv shartnomalari va to'lovlar manbai.
abstract interface class SalesRepository {
  /// Nima o'zgargani bilan (faqat ta'sirlangan shartnoma qayta o'qiladi).
  Stream<DataChange> get changes;

  Future<List<Sale>> getSales();

  Future<Sale?> getSale(int id);

  Future<List<Payment>> getPayments();

  Future<List<Payment>> getPaymentsOf(int saleId);

  /// Bitta shartnoma va uning to'lovlarini serverdan qayta o'qiydi (yozuvdan keyin).
  /// Shartnoma bekor qilingan yoki yo'q — `sale: null`; o'qib bo'lmasa — xato (ro'yxat to'liq qayta yuklanadi).
  Future<({Sale? sale, List<Payment> payments})> reloadSale(int id);

  /// Mashinani "sotilgan" qiladi, shartnoma va birinchi to'lovni bitta
  /// tranzaksiyada yozadi. Mashina allaqachon sotilgan bo'lsa [AppFailure].
  Future<int> createSale(Sale sale, Payment? firstPayment);

  /// Server rejimida server bergan kvitansiya raqamini qaytaradi (lokalda null).
  Future<String?> addPayment(Payment payment);

  Future<void> deletePayment(int id);

  Future<void> voidPayment({required int id, required String reason, required DateTime at});

  /// Mijoz pasportining oldi ([back] = false) yoki orqa tomoni rasmini saqlaydi (qo'shish yoki almashtirish).
  Future<void> setPassportPhoto({required int saleId, required String path, bool back = false});

  /// ID-karta raqami va JShShIR ni yangilaydi (bo'sh satr — o'chirish).
  Future<void> updatePassportIds({required int saleId, required String number, required String pinfl});

  /// Sotuvni bekor qiladi, mashinani omborga qaytaradi (M-1: to'lovlar serverda tarixda qoladi).
  /// [refundAmount] — mijozga qaytarilgan (0 … to'langan); null — server hammasini qaytarilgan deb oladi.
  Future<void> cancelSale(int saleId, {int? refundAmount, String reason = 'Sotuv bekor qilindi'});

  /// Mijozga ochiq qarz havolasi tokenini yaratadi (bor bo'lsa — o'shani qaytaradi).
  Future<String> createPublicLink(int saleId);

  /// Havolani bekor qiladi: eski manzil darhol ishlamaydi.
  Future<void> revokePublicLink(int saleId);


  /// Shu sotuvning telefonda olingan pasport rasmlaridan biri serverga hali yetib bormagan.
  Future<bool> passportPhotosPending(int saleId);
}

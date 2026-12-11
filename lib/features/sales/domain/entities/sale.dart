import 'package:equatable/equatable.dart';

import '../../../../core/utils/dates.dart';

enum SaleType { cash, plan }

/// Qo'lda kiritilgan oylik reja qatori (backend `schedule`): oylar summasi teng bo'lmasligi mumkin.
typedef ScheduleRow = ({DateTime dueDate, int amount});

/// M-1: bekor qilingan sotuv (backend `cancel` bloki). To'lovlar tarixda qoladi; [refundAmount] — mijozga qaytarilgan
/// (bekor qilingan kuni kassadan chiqim), [keptAmount] — ushlab qolingan (shu kuni daromad).
/// Eski bekor qilishda (to'lovlari void) va avvalgi sotuvda [refundAmount] null.
class SaleCancel extends Equatable {
  const SaleCancel({this.refundAmount, this.refundDate, this.keptAmount = 0, this.reason = '', this.by = ''});

  final int? refundAmount;
  final DateTime? refundDate;
  final int keptAmount;
  final String reason;
  final String by;

  @override
  List<Object?> get props => [refundAmount, refundDate, keptAmount, reason, by];
}

/// Sotuv shartnomasi. Shartlar sotuv paytida saqlanadi va keyin o'zgarmaydi.
class Sale extends Equatable {
  const Sale({
    this.id,
    required this.carId,
    required this.buyerName,
    this.buyerPhone = '',
    this.passportPhoto = '',
    this.passportPhotoBack = '',
    this.passportPinfl = '',
    this.passportNumber = '',
    required this.type,
    required this.saleDate,
    required this.price,
    required this.downPayment,
    this.actualDownPayment,
    this.months = 0,
    this.firstDueDate,
    this.ratePercent = 0,
    this.monthlyPayment = 0,
    this.lastPayment = 0,
    this.financed = 0,
    this.note = '',
    this.currency = 'UZS',
    this.isLegacy = false,
    this.customSchedule = const [],
    required this.createdAt,
    this.createdByName = '',
    this.publicLinkToken = '',
    this.cancel,
  });

  final int? id;
  final int carId;
  final String buyerName;
  final String buyerPhone;

  /// Pasportning oldi tomoni: telefondagi fayl yo'li yoki serverdagi manzil (URL / `/sales/:id/passport-photo`).
  final String passportPhoto;

  /// Pasportning orqa tomoni (xuddi shunday).
  final String passportPhotoBack;

  /// JShShIR (shaxsiy raqam, 14 raqam). Saytda qo'lda kiritiladi, ixtiyoriy.
  final String passportPinfl;

  /// ID-karta / pasport raqami ("AD1234567"). Ixtiyoriy.
  final String passportNumber;
  final SaleType type;
  final DateTime saleDate;
  final int price;
  final int downPayment;

  /// Boshlang'ich to'lovdan amalda olingan summa (kelishilgandan kam bo'lishi mumkin).
  final int? actualDownPayment;
  final int months;

  /// Birinchi oylik to'lov sanasi. Null bo'lsa, sotuvdan bir oy keyin (eski shartnomalar).
  final DateTime? firstDueDate;
  final double ratePercent;
  final int monthlyPayment;
  final int lastPayment;

  /// Bo'lib to'lanadigan summa: qoldiq + ustama.
  final int financed;
  final String note;
  final String currency;

  /// "Avvalgi mashinalar": ilovadan oldin sotilgan, tarixdan kiritilgan shartnoma.
  final bool isLegacy;

  /// Qo'lda kiritilgan reja (bo'sh — oylar teng: [monthlyPayment], oxirgisi [lastPayment]).
  final List<ScheduleRow> customSchedule;

  final DateTime createdAt;

  /// Kim kiritgan (xodim yoki egasi ismi; eski yozuvlarda bo'sh) — egasi ko'radi.
  final String createdByName;

  /// Mijozga ochiq qarz havolasi tokeni (`<sayt>/q/<token>`); bo'sh — havola yo'q.
  final String publicLinkToken;

  /// M-1: faqat bekor qilingan sotuvda (null — faol yoki yopilgan).
  final SaleCancel? cancel;

  bool get isCancelled => cancel != null;

  bool get hasCustomSchedule => isPlan && customSchedule.length == months && months > 0;

  bool get isPlan => type == SaleType.plan;

  /// Naqd sotuv yoki muddati 1 oy va undan ko'p bo'lmagan reja (to'liq to'lov). Bu yerda 1 oy ham nasiya.
  /// Shartnoma hisob-kitobi o'zgarmaydi — faqat guruhlash.
  bool get isCashLike => !isPlan || months < 1;

  DateTime get firstDue => firstDueDate ?? addMonths(saleDate, 1);

  /// Shartnomaning oylik to'lov kuni (O-7, `paymentDayOf`): 31-sanadagi sotuvda 31 (fevralda 28/29).
  int get paymentDay => paymentDayOf(saleDate, firstDueDate);

  /// N-oy to'lov sanasi (1 dan boshlab): birinchi sana oyi + (N−1), to'lov kuni bilan, qisqa oyda oxirgi kun
  /// (31.01 → 28.02, 31.03, 30.04 …; backend va veb bilan bir xil).
  DateTime dueDate(int number) =>
      hasCustomSchedule ? customSchedule[number - 1].dueDate : monthDayClamped(firstDue, number - 1, paymentDay);

  /// N-oy summasi (1 dan boshlab).
  int installmentAmount(int number) =>
      hasCustomSchedule ? customSchedule[number - 1].amount : (number == months ? lastPayment : monthlyPayment);

  int get contractTotal => isPlan ? downPayment + financed : price;

  int get markup => isPlan ? financed - (price - downPayment) : 0;

  /// Amalda olingan boshlang'ich to'lov (kiritilmagan bo'lsa to'liq olingan deb hisoblanadi).
  int get initialDownPaymentPaid => actualDownPayment ?? downPayment;

  Sale copyWith({String? passportPhoto, String? passportPhotoBack, String? passportPinfl, String? passportNumber}) {
    return Sale(
      id: id,
      carId: carId,
      buyerName: buyerName,
      buyerPhone: buyerPhone,
      passportPhoto: passportPhoto ?? this.passportPhoto,
      passportPhotoBack: passportPhotoBack ?? this.passportPhotoBack,
      passportPinfl: passportPinfl ?? this.passportPinfl,
      passportNumber: passportNumber ?? this.passportNumber,
      type: type,
      saleDate: saleDate,
      price: price,
      downPayment: downPayment,
      actualDownPayment: actualDownPayment,
      months: months,
      firstDueDate: firstDueDate,
      ratePercent: ratePercent,
      monthlyPayment: monthlyPayment,
      lastPayment: lastPayment,
      financed: financed,
      note: note,
      currency: currency,
      isLegacy: isLegacy,
      customSchedule: customSchedule,
      createdAt: createdAt,
      createdByName: createdByName,
      publicLinkToken: publicLinkToken,
      cancel: cancel,
    );
  }

  @override
  List<Object?> get props => [
    id,
    carId,
    buyerName,
    buyerPhone,
    passportPhoto,
    passportPhotoBack,
    passportPinfl,
    passportNumber,
    type,
    saleDate,
    price,
    downPayment,
    actualDownPayment,
    months,
    firstDueDate,
    ratePercent,
    monthlyPayment,
    lastPayment,
    financed,
    note,
    currency,
    isLegacy,
    customSchedule,
    createdAt,
    createdByName,
    publicLinkToken,
    cancel,
  ];
}

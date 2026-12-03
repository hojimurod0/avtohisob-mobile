import 'package:equatable/equatable.dart';

import '../../../../core/utils/format.dart';

enum CarStatus { stock, sold }

class Car extends Equatable {
  const Car({
    this.id,
    required this.model,
    this.year,
    this.plate = '',
    required this.price,
    this.status = CarStatus.stock,
    this.note = '',
    this.sellerName = '',
    this.sellerPhone = '',
    this.sellerPassportNumber = '',
    this.sellerPassportPinfl = '',
    this.sellerPassportPhoto = '',
    this.sellerPassportPhotoBack = '',
    this.purchasePrice = 0,
    this.totalExpenses,
    this.costTotal,
    this.expensesTotal,
    this.profit,
    this.createdByName = '',
    this.soldByName = '',
    this.coverPhotoId = '',
    this.photoCount = 0,
    this.color = '',
    this.mileage,
    required this.createdAt,
  });

  final int? id;
  final String model;
  final int? year;
  final String plate;

  /// Sotish narxi.
  final int price;
  final CarStatus status;
  final String note;

  /// Kimdan olingan (sotuvchi): ism va telefon (`+998 90 123 45 67` ko'rinishida yoki bo'sh).
  final String sellerName;
  final String sellerPhone;

  /// Kimdan olingani hujjati — sotuvdagi xaridor pasporti bilan bir xil qoidalar (`passport_validation.dart`).
  /// Veb: ID-karta raqami ("AD1234567") va JShShIR (14 raqam). Telefon: pasport rasmi (oldi va orqasi).
  final String sellerPassportNumber;
  final String sellerPassportPinfl;

  /// Telefondagi fayl yo'li yoki serverdagi manzil; bo'sh — rasm yo'q.
  final String sellerPassportPhoto;
  final String sellerPassportPhotoBack;

  /// Serverdagi `purchase_price` (bo'lsa). Asosiy olingan narx — "Mashina olingan narxi" xarajati (`costs` bo'limi).
  final int purchasePrice;

  /// Serverdagi `total_expenses`: mashinaning barcha xarajatlari yig'indisi (olingan narx yozuvi bilan).
  /// null — server bermadi (noma'lum), 0 — xarajat yozuvi yo'q.
  final int? totalExpenses;

  /// v3 server: tannarx (`cost_total` = olingan narx + xarajatlar). null — eski server (xulosa yo'q).
  /// Foyda shundan hisoblanadi — `purchasePrice + totalExpenses` QILINMAYDI (ikki marta hisoblash).
  final int? costTotal;

  /// v3 server: olingan narxsiz xarajatlar (`expenses_total`).
  final int? expensesTotal;

  /// v3 server: sotuv foydasi (`profit`): faqat sotilgan va olingan narxi kiritilgan mashinada, aks holda null.
  final int? profit;

  /// Mashinani omborga qo'shgan (`created_by.name`, o'sha paytdagi ism). Bo'sh — eski yozuv yoki noma'lum.
  final String createdByName;

  /// Mashinani sotgan (`sale.sold_by.name`). Bo'sh — sotilmagan, eski sotuv yoki noma'lum.
  final String soldByName;

  /// Serverdagi asosiy rasm (bo'sh — rasm yo'q) va rasmlar soni.
  final String coverPhotoId;
  final int photoCount;

  /// Rangi (bo'sh — kiritilmagan) va probegi km da (null — kiritilmagan). Eski server bermasa — bo'sh/null.
  final String color;
  final int? mileage;
  final DateTime createdAt;

  bool get inStock => status == CarStatus.stock;

  bool get hasSeller => sellerName.isNotEmpty || sellerPhone.isNotEmpty;

  /// Sotish narxi kiritilganmi (0 — belgilanmagan, narx sotish paytida yoziladi).
  bool get hasPrice => price > 0;

  /// Kartada ko'rsatiladigan narx.
  String get priceText => hasPrice ? formatMln(price) : 'Narx belgilanmagan';

  String get details => year == null ? '' : '$year-yil';

  /// Probeg ko'rinishi: "120 000 km" (kiritilmagan — bo'sh).
  String get mileageText => mileage == null ? '' : '${formatMoneyPlain(mileage!)} km';

  bool get hasSellerPassport =>
      sellerPassportNumber.isNotEmpty ||
      sellerPassportPinfl.isNotEmpty ||
      sellerPassportPhoto.isNotEmpty ||
      sellerPassportPhotoBack.isNotEmpty;

  Car copyWith({
    int? id,
    String? model,
    int? year,
    String? plate,
    int? price,
    CarStatus? status,
    String? note,
    String? sellerName,
    String? sellerPhone,
    String? sellerPassportNumber,
    String? sellerPassportPinfl,
    String? sellerPassportPhoto,
    String? sellerPassportPhotoBack,
    int? purchasePrice,
    int? totalExpenses,
    int? costTotal,
    int? expensesTotal,
    int? profit,
    String? createdByName,
    String? soldByName,
    String? coverPhotoId,
    int? photoCount,
    String? color,
    int? mileage,
    DateTime? createdAt,
  }) => Car(
    id: id ?? this.id,
    model: model ?? this.model,
    year: year ?? this.year,
    plate: plate ?? this.plate,
    price: price ?? this.price,
    status: status ?? this.status,
    note: note ?? this.note,
    sellerName: sellerName ?? this.sellerName,
    sellerPhone: sellerPhone ?? this.sellerPhone,
    sellerPassportNumber: sellerPassportNumber ?? this.sellerPassportNumber,
    sellerPassportPinfl: sellerPassportPinfl ?? this.sellerPassportPinfl,
    sellerPassportPhoto: sellerPassportPhoto ?? this.sellerPassportPhoto,
    sellerPassportPhotoBack: sellerPassportPhotoBack ?? this.sellerPassportPhotoBack,
    purchasePrice: purchasePrice ?? this.purchasePrice,
    totalExpenses: totalExpenses ?? this.totalExpenses,
    costTotal: costTotal ?? this.costTotal,
    expensesTotal: expensesTotal ?? this.expensesTotal,
    profit: profit ?? this.profit,
    createdByName: createdByName ?? this.createdByName,
    soldByName: soldByName ?? this.soldByName,
    coverPhotoId: coverPhotoId ?? this.coverPhotoId,
    photoCount: photoCount ?? this.photoCount,
    color: color ?? this.color,
    mileage: mileage ?? this.mileage,
    createdAt: createdAt ?? this.createdAt,
  );

  @override
  List<Object?> get props => [
    id,
    model,
    year,
    plate,
    price,
    status,
    note,
    sellerName,
    sellerPhone,
    sellerPassportNumber,
    sellerPassportPinfl,
    sellerPassportPhoto,
    sellerPassportPhotoBack,
    purchasePrice,
    totalExpenses,
    costTotal,
    expensesTotal,
    profit,
    createdByName,
    soldByName,
    coverPhotoId,
    photoCount,
    color,
    mileage,
    createdAt,
  ];
}

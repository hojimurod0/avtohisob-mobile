import 'package:json_annotation/json_annotation.dart';

import '../../domain/entities/car.dart';
import '../../domain/logic/car_validation.dart' show formatUzPlate, isNoPlate, isSpecialPlate, newNoPlateValue, noPlateValue;
import '../../../../core/utils/format.dart' show normalizePlate;
import '../../../../core/network/json_parsers.dart';

part 'car_dto.g.dart';

/// `GET /cars`, `GET /cars/:id` javobidagi mashina.
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class CarDto {
  const CarDto({
    required this.id,
    required this.model,
    this.year,
    required this.plate,
    required this.price,
    required this.status,
    required this.note,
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
    this.createdBy = '',
    this.soldBy = '',
    this.coverPhotoId = '',
    this.photoCount = 0,
    this.color = '',
    this.mileage,
    this.createdAt,
  });

  @JsonKey(fromJson: intFrom)
  final int id;
  @JsonKey(fromJson: strFrom)
  final String model;
  @JsonKey(fromJson: intOrNull)
  final int? year;
  @JsonKey(fromJson: strFrom)
  final String plate;
  @JsonKey(fromJson: intFrom)
  final int price;
  @JsonKey(fromJson: strFrom)
  final String status;
  @JsonKey(fromJson: strFrom)
  final String note;

  /// Kimdan olingan (backend v1.6.0). Bo'sh bo'lsa — telefonda qolgan eski yozuv ishlatiladi.
  @JsonKey(fromJson: strFrom)
  final String sellerName;
  @JsonKey(fromJson: strFrom)
  final String sellerPhone;

  /// Kimdan olingani hujjati (backend v1.6.0: `seller_passport`, `seller_pinfl`). Eski backend bermasa — bo'sh.
  @JsonKey(name: 'seller_passport', fromJson: strFrom)
  final String sellerPassportNumber;
  @JsonKey(name: 'seller_pinfl', fromJson: strFrom)
  final String sellerPassportPinfl;

  /// Serverdagi rasm yo'li (`/cars/:id/passport-photo`, faqat token bilan ochiladi).
  @JsonKey(fromJson: strFrom)
  final String sellerPassportPhoto;
  @JsonKey(fromJson: strFrom)
  final String sellerPassportPhotoBack;

  /// Tannarx xulosasi (bo'lsa): `purchase_price` va barcha xarajatlar yig'indisi `total_expenses` (olingan narx bilan).
  @JsonKey(fromJson: intFrom)
  final int purchasePrice;
  @JsonKey(fromJson: intOrNull)
  final int? totalExpenses;

  /// v3: `cost_total` (= olingan narx + xarajatlar), `expenses_total` (olingan narxsiz), `profit` (sotilmagan — null).
  /// Eski server bermaydi — null.
  @JsonKey(fromJson: intOrNull)
  final int? costTotal;
  @JsonKey(fromJson: intOrNull)
  final int? expensesTotal;
  @JsonKey(fromJson: intOrNull)
  final int? profit;

  /// v3: kim omborga qo'shgan (`created_by: {id, name} | null`) va kim sotgan (`sale.sold_by: {id, name} | null`).
  @JsonKey(fromJson: personName)
  final String createdBy;
  @JsonKey(name: 'sale', fromJson: soldByName)
  final String soldBy;

  /// Faqat ro'yxatda (`GET /cars`): asosiy rasm (kartadagi kichik rasm) va rasmlar soni. Rasm yo'q — bo'sh.
  @JsonKey(fromJson: strFrom)
  final String coverPhotoId;
  @JsonKey(fromJson: intFrom)
  final int photoCount;

  /// Rangi va probegi (km). Eski server bermasa — bo'sh / null.
  @JsonKey(fromJson: strFrom)
  final String color;
  @JsonKey(fromJson: intOrNull)
  final int? mileage;
  @JsonKey(fromJson: dateOrNull)
  final DateTime? createdAt;

  factory CarDto.fromJson(Map<String, dynamic> json) => _$CarDtoFromJson(json);

  Car toEntity() => Car(
    id: id,
    model: model,
    year: year,
    // Server raqamni bo'sh joysiz saqlaydi ("01A123BC") — ilovada "01 A 123 BC" ko'rinishida.
    plate: formatUzPlate(plate),
    price: price,
    status: status.toLowerCase() == 'sold' ? CarStatus.sold : CarStatus.stock,
    note: note,
    sellerName: sellerName.trim(),
    sellerPhone: sellerPhone.trim(),
    sellerPassportNumber: sellerPassportNumber.trim().toUpperCase(),
    sellerPassportPinfl: sellerPassportPinfl.trim(),
    sellerPassportPhoto: sellerPassportPhoto,
    sellerPassportPhotoBack: sellerPassportPhotoBack,
    purchasePrice: purchasePrice,
    totalExpenses: totalExpenses,
    costTotal: costTotal,
    expensesTotal: expensesTotal,
    profit: profit,
    createdByName: createdBy,
    soldByName: soldBy,
    coverPhotoId: coverPhotoId,
    photoCount: photoCount,
    color: color.trim(),
    mileage: mileage,
    createdAt: createdAt ?? DateTime.now(),
  );

  bool get hasSeller => sellerName.trim().isNotEmpty || sellerPhone.trim().isNotEmpty;
}

/// `{id, name} | null` → ism (yo'q — bo'sh).
String personName(Object? v) => v is Map ? strFrom(v['name']).trim() : '';

/// Mashinadagi `sale: {..., sold_by: {id, name} | null} | null` → sotgan foydalanuvchi ismi.
String soldByName(Object? sale) => sale is Map ? personName(sale['sold_by']) : '';

/// `POST /cars` va `PUT /cars/:id` so'rov tanasi.
///
/// Server faqat Swagger'dagi maydonlarni qabul qiladi (`CreateCarDto`: model, year, plate, price, seller_name, seller_phone,
/// seller_passport, seller_pinfl, color, mileage). Yangi mashinada bo'sh pasport, rang va probeg yuborilmaydi; tahrirda
/// bo'sh satr (probeg — null) yuboriladi — server uni "o'chirish" deb tushunadi. Pasport rasmlari alohida yuklanadi (`POST /cars/:id/passport-photo[-back]`).
@JsonSerializable(fieldRename: FieldRename.snake, createFactory: false, includeIfNull: false)
class CarRequestDto {
  const CarRequestDto({
    required this.model,
    required this.year,
    this.plate,
    this.price,
    this.sellerName,
    this.sellerPhone,
    this.sellerPassportNumber,
    this.sellerPassportPinfl,
    this.color,
    this.mileage,
    this.clearMileage = false,
  });

  factory CarRequestDto.fromEntity(Car car) => CarRequestDto(
    model: car.model.trim(),
    year: car.year,
    plate: _apiPlate(car),
    price: car.price,
    sellerName: car.sellerName.trim(),
    sellerPhone: apiPhone(car.sellerPhone) ?? '',
    sellerPassportNumber: car.sellerPassportNumber.trim().isEmpty && car.id == null ? null : car.sellerPassportNumber.trim().toUpperCase(),
    sellerPassportPinfl: car.sellerPassportPinfl.trim().isEmpty && car.id == null ? null : car.sellerPassportPinfl.trim(),
    color: car.color.trim().isEmpty && car.id == null ? null : car.color.trim(),
    mileage: car.mileage,
    clearMileage: car.id != null,
  );

  /// Backend talabi: davlat raqami bo'sh joysiz, katta harflarda ("01A123AA").
  /// Raqamsiz: tahrirda oddiy "RAQAMSIZ" kelsa — yuborilmaydi (serverdagi noyob qiymati qoladi);
  /// yangi mashinada — noyob qiymat ("RAQAMSIZK9X2QA"), aks holda server ikkinchisini rad etadi.
  static String? _apiPlate(Car car) {
    final p = normalizePlate(car.plate);
    if (isNoPlate(p)) {
      if (p != noPlateValue) return p;
      return car.id != null ? null : newNoPlateValue();
    }
    return isSpecialPlate(car.plate) ? car.plate.trim().toUpperCase() : p;
  }

  final String model;
  final int? year;
  final String? plate;
  final int? price;
  final String? sellerName;
  final String? sellerPhone;
  @JsonKey(name: 'seller_passport')
  final String? sellerPassportNumber;
  @JsonKey(name: 'seller_pinfl')
  final String? sellerPassportPinfl;
  final String? color;

  /// Probeg (km). Tahrirda null ham yuboriladi ([clearMileage]) — server eski qiymatni o'chiradi.
  @JsonKey(includeToJson: false)
  final int? mileage;
  @JsonKey(includeToJson: false)
  final bool clearMileage;

  Map<String, dynamic> toJson() {
    final json = _$CarRequestDtoToJson(this);
    if (mileage != null || clearMileage) json['mileage'] = mileage;
    return json;
  }
}

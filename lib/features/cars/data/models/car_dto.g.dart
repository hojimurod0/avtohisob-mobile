// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'car_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CarDto _$CarDtoFromJson(Map<String, dynamic> json) => CarDto(
  id: intFrom(json['id']),
  model: strFrom(json['model']),
  year: intOrNull(json['year']),
  plate: strFrom(json['plate']),
  price: intFrom(json['price']),
  status: strFrom(json['status']),
  note: strFrom(json['note']),
  sellerName: json['seller_name'] == null ? '' : strFrom(json['seller_name']),
  sellerPhone: json['seller_phone'] == null
      ? ''
      : strFrom(json['seller_phone']),
  sellerPassportNumber: json['seller_passport'] == null
      ? ''
      : strFrom(json['seller_passport']),
  sellerPassportPinfl: json['seller_pinfl'] == null
      ? ''
      : strFrom(json['seller_pinfl']),
  sellerPassportPhoto: json['seller_passport_photo'] == null
      ? ''
      : strFrom(json['seller_passport_photo']),
  sellerPassportPhotoBack: json['seller_passport_photo_back'] == null
      ? ''
      : strFrom(json['seller_passport_photo_back']),
  purchasePrice: json['purchase_price'] == null
      ? 0
      : intFrom(json['purchase_price']),
  totalExpenses: intOrNull(json['total_expenses']),
  createdAt: dateOrNull(json['created_at']),
);

Map<String, dynamic> _$CarRequestDtoToJson(CarRequestDto instance) =>
    <String, dynamic>{
      'model': instance.model,
      'year': ?instance.year,
      'plate': ?instance.plate,
      'price': ?instance.price,
      'seller_name': ?instance.sellerName,
      'seller_phone': ?instance.sellerPhone,
      'seller_passport': ?instance.sellerPassportNumber,
      'seller_pinfl': ?instance.sellerPassportPinfl,
    };

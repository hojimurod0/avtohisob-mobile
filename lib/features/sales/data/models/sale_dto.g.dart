// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sale_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SaleCarDto _$SaleCarDtoFromJson(Map<String, dynamic> json) => SaleCarDto(
  id: intOrNull(json['id']),
  model: strFrom(json['model']),
  plate: strFrom(json['plate']),
  year: intOrNull(json['year']),
);

SaleDto _$SaleDtoFromJson(Map<String, dynamic> json) => SaleDto(
  id: intFrom(json['id']),
  carId: intOrNull(json['car_id']),
  car: json['car'] == null
      ? null
      : SaleCarDto.fromJson(json['car'] as Map<String, dynamic>),
  buyerName: strFrom(json['buyer_name']),
  buyerPhone: strFrom(json['buyer_phone']),
  passportPhoto: strFrom(json['passport_photo']),
  passportPhotoBack: json['passport_photo_back'] == null
      ? ''
      : strFrom(json['passport_photo_back']),
  passportPinfl: json['passport_pinfl'] == null
      ? ''
      : strFrom(json['passport_pinfl']),
  passportNumber: json['passport_number'] == null
      ? ''
      : strFrom(json['passport_number']),
  type: strFrom(json['type']),
  saleDate: dateOrNull(json['sale_date']),
  price: intFrom(json['price']),
  downPayment: intFrom(json['down_payment']),
  actualDownPayment: intOrNull(json['actual_down_payment']),
  months: intFrom(json['months']),
  firstDueDate: dateOrNull(json['first_due_date']),
  monthlyPayment: intFrom(json['monthly_payment']),
  lastPayment: intFrom(json['last_payment']),
  financed: intFrom(json['financed']),
  note: strFrom(json['note']),
  status: strFrom(json['status']),
  isLegacy: json['is_legacy'] == null ? false : _boolFrom(json['is_legacy']),
  schedule: json['schedule'] == null
      ? const []
      : _scheduleFrom(json['schedule']),
  createdAt: dateOrNull(json['created_at']),
  createdBy: json['created_by'] == null
      ? ''
      : createdByName(json['created_by']),
  publicLink: json['public_link'] == null
      ? ''
      : _publicLinkToken(json['public_link']),
  cancel: saleCancelFrom(json['cancel']),
);

Map<String, dynamic> _$SaleRequestDtoToJson(SaleRequestDto instance) =>
    <String, dynamic>{
      'car_id': instance.carId,
      'buyer_name': instance.buyerName,
      'buyer_phone': ?instance.buyerPhone,
      'passport_pinfl': ?instance.passportPinfl,
      'passport_number': ?instance.passportNumber,
      'type': instance.type,
      'sale_date': instance.saleDate,
      'price': instance.price,
      'down_payment': ?instance.downPayment,
      'actual_down_payment': ?instance.actualDownPayment,
      'months': ?instance.months,
      'first_due_date': ?instance.firstDueDate,
      'note': ?instance.note,
    };

PaymentDto _$PaymentDtoFromJson(Map<String, dynamic> json) => PaymentDto(
  id: intFrom(json['id']),
  saleId: intFrom(json['sale_id']),
  date: dateFrom(json['date']),
  amount: intFrom(json['amount']),
  kind: strFrom(json['kind']),
  method: strFrom(json['method']),
  note: strFrom(json['note']),
  contractAmount: intOrNull(json['contract_amount']),
  receiptNumber: strFrom(json['receipt_number']),
  isVoided: boolFrom(json['is_voided']),
  voidReason: strFrom(json['void_reason']),
  voidedAt: dateOrNull(json['voided_at']),
  createdBy: json['created_by'] == null
      ? ''
      : createdByName(json['created_by']),
);

Map<String, dynamic> _$PaymentRequestDtoToJson(PaymentRequestDto instance) =>
    <String, dynamic>{
      'amount': instance.amount,
      'date': instance.date,
      'method': instance.method,
      'note': ?instance.note,
    };

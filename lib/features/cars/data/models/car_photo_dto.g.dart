// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'car_photo_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CarPhotoDto _$CarPhotoDtoFromJson(Map<String, dynamic> json) => CarPhotoDto(
  id: strFrom(json['id']),
  carId: intFrom(json['car_id']),
  position: json['position'] == null ? 0 : intFrom(json['position']),
  createdAt: dateOrNull(json['created_at']),
);

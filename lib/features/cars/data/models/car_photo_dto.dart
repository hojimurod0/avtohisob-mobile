import 'package:json_annotation/json_annotation.dart';

import '../../../../core/network/json_parsers.dart';
import '../../domain/entities/car_photo.dart';

part 'car_photo_dto.g.dart';

/// `GET /cars/:id/photos` ro'yxatidagi va `POST /cars/:id/photos` javobidagi rasm.
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class CarPhotoDto {
  const CarPhotoDto({required this.id, required this.carId, this.position = 0, this.createdAt});

  /// Rasm identifikatori satrligicha qoladi (ilova ichidagi raqamga aylantirilmaydi).
  @JsonKey(fromJson: strFrom)
  final String id;
  @JsonKey(fromJson: intFrom)
  final int carId;
  @JsonKey(fromJson: intFrom)
  final int position;
  @JsonKey(fromJson: dateOrNull)
  final DateTime? createdAt;

  factory CarPhotoDto.fromJson(Map<String, dynamic> json) => _$CarPhotoDtoFromJson(json);

  CarPhoto toEntity() => CarPhoto(id: id, carId: carId, position: position, createdAt: createdAt);
}

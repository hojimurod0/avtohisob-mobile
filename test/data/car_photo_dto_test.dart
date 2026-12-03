import 'package:avtohisob/features/cars/data/models/car_dto.dart';
import 'package:avtohisob/features/cars/data/models/car_photo_dto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('server rasmi: identifikator satr bo‘lib qoladi, tartib va sana o‘qiladi', () {
    final photo = CarPhotoDto.fromJson({
      'id': '7f1c2d3e-0000-4000-a000-000000000001',
      'car_id': 'c0ffee00-0000-4000-a000-000000000002',
      'position': 2,
      'created_at': '2026-11-29T10:00:00.000Z',
      'url': '/api/v1/cars/c0ffee00-0000-4000-a000-000000000002/photos/7f1c2d3e-0000-4000-a000-000000000001',
    }).toEntity();
    expect(photo.id, '7f1c2d3e-0000-4000-a000-000000000001');
    expect(photo.carId, greaterThan(0));
    expect(photo.position, 2);
    expect(photo.createdAt, isNotNull);
  });

  test('pozitsiya bo‘lmasa — 0', () {
    expect(CarPhotoDto.fromJson({'id': 'a', 'car_id': 'b'}).toEntity().position, 0);
  });

  Map<String, dynamic> car([Map<String, dynamic> extra = const {}]) => {
    'id': 'car-1',
    'model': 'Cobalt',
    'plate': '01A123BC',
    'price': 10000,
    'status': 'stock',
    'note': '',
    ...extra,
  };

  test('mashina ro‘yxatida asosiy rasm va rasmlar soni', () {
    final c = CarDto.fromJson(car({'cover_photo_id': 'photo-1', 'photo_count': 3})).toEntity();
    expect(c.coverPhotoId, 'photo-1');
    expect(c.photoCount, 3);
  });

  test('rasm yo‘q (null) yoki eski server bermasa — bo‘sh', () {
    final none = CarDto.fromJson(car({'cover_photo_id': null, 'photo_count': 0})).toEntity();
    expect(none.coverPhotoId, isEmpty);
    expect(none.photoCount, 0);
    final old = CarDto.fromJson(car()).toEntity();
    expect(old.coverPhotoId, isEmpty);
    expect(old.photoCount, 0);
  });
}

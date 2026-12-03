import 'dart:typed_data';

import 'package:avtohisob/core/error/app_failure.dart';
import 'package:avtohisob/core/events/data_changes.dart';
import 'package:avtohisob/core/network/api_exceptions.dart';
import 'package:avtohisob/features/cars/data/datasources/car_photos_remote_data_source.dart';
import 'package:avtohisob/features/cars/data/legacy_car_photo_store.dart';
import 'package:avtohisob/features/cars/data/models/car_photo_dto.dart';
import 'package:avtohisob/features/cars/data/repositories/remote_car_photo_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fakes.dart';

class _FakeRemote implements CarPhotosRemoteDataSource {
  final photos = <CarPhotoDto>[];
  final uploaded = <String>[];
  final deleted = <String>[];
  int imageCalls = 0;

  /// Fayl yo'li → yuklashda tashlanadigan xato.
  final failOn = <String, Object>{};
  Object? failImage;

  @override
  Future<List<CarPhotoDto>> getPhotos(int carId) async => List.of(photos);

  @override
  Future<CarPhotoDto> addPhoto(int carId, String filePath) async {
    final error = failOn[filePath];
    if (error != null) throw error;
    uploaded.add(filePath);
    final dto = CarPhotoDto(id: 'p${uploaded.length}', carId: carId, position: photos.length);
    photos.add(dto);
    return dto;
  }

  @override
  Future<void> deletePhoto(int carId, String photoId) async {
    deleted.add(photoId);
    photos.removeWhere((p) => p.id == photoId);
  }

  @override
  Future<Uint8List> getImage(int carId, String photoId) async {
    imageCalls++;
    if (failImage != null) throw failImage!;
    return Uint8List.fromList([1, 2, 3]);
  }
}

void main() {
  late _FakeRemote remote;
  late DataChanges changes;
  late FakePhotos device;
  late RemoteCarPhotoRepository repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    remote = _FakeRemote();
    changes = DataChanges();
    device = FakePhotos();
    repo = RemoteCarPhotoRepository(remote: remote, changes: changes, device: device);
  });

  test('ro‘yxat tartib (position) bo‘yicha', () async {
    remote.photos.addAll(const [
      CarPhotoDto(id: 'b', carId: 1, position: 1),
      CarPhotoDto(id: 'a', carId: 1, position: 0),
    ]);
    expect((await repo.getPhotos(1)).map((p) => p.id), ['a', 'b']);
  });

  test('qo‘shish va o‘chirish mashinalar ro‘yxatini yangilaydi (kartadagi rasm)', () async {
    final before = changes.generation;
    final photo = await repo.addPhoto(1, '/tmp/a.jpg');
    expect(photo.id, 'p1');
    expect(changes.generation, before + 1);
    await repo.deletePhoto(1, photo.id);
    expect(remote.deleted, ['p1']);
    expect(changes.generation, before + 2);
  });

  test('server xatosi tushunarli xabarga aylanadi', () async {
    remote.failOn['/x.jpg'] = const ValidationException("Bitta mashinaga eng ko'pi bilan 8 ta rasm", code: 'CAR_PHOTO_LIMIT');
    await expectLater(repo.addPhoto(1, '/x.jpg'), throwsA(isA<AppFailure>()));
  });

  test('rasm baytlari xotirada saqlanadi; o‘chirilgach qayta so‘raladi', () async {
    expect(await repo.loadImage(1, 'p'), [1, 2, 3]);
    expect(await repo.loadImage(1, 'p'), [1, 2, 3]);
    expect(remote.imageCalls, 1);
    await repo.deletePhoto(1, 'p');
    await repo.loadImage(1, 'p');
    expect(remote.imageCalls, 2);
  });

  test('bir vaqtda ikki joy so‘rasa — bitta so‘rov', () async {
    await Future.wait([repo.loadImage(1, 'q'), repo.loadImage(1, 'q')]);
    expect(remote.imageCalls, 1);
  });

  test('rasmni olib bo‘lmasa — null (xato tashlanmaydi)', () async {
    remote.failImage = const NotFoundException();
    expect(await repo.loadImage(1, 'z'), isNull);
  });

  group('telefondagi eski rasmlarni ko‘chirish', () {
    test('hammasi yuklanadi, telefondagi fayllar va ro‘yxat tozalanadi', () async {
      await LegacyCarPhotoStore.save(5, ['/a.jpg', '/b.jpg']);
      final before = changes.generation;
      expect(await repo.moveLocalPhotos(5), 2);
      expect(remote.uploaded, ['/a.jpg', '/b.jpg']);
      expect(device.deleted, ['/a.jpg', '/b.jpg']);
      expect(await LegacyCarPhotoStore.list(5), isEmpty);
      expect(changes.generation, greaterThan(before));
    });

    test('bir mashina uchun bir marta', () async {
      await LegacyCarPhotoStore.save(5, ['/a.jpg']);
      await repo.moveLocalPhotos(5);
      await LegacyCarPhotoStore.save(5, ['/c.jpg']);
      expect(await repo.moveLocalPhotos(5), 0);
      expect(remote.uploaded, ['/a.jpg']);
    });

    test('internet yo‘q — qolganlari saqlanadi va keyingi safar ko‘chiriladi', () async {
      await LegacyCarPhotoStore.save(5, ['/a.jpg', '/b.jpg', '/c.jpg']);
      remote.failOn['/b.jpg'] = const NetworkException();
      expect(await repo.moveLocalPhotos(5), 1);
      expect(await LegacyCarPhotoStore.list(5), ['/b.jpg', '/c.jpg']);
      expect(device.deleted, ['/a.jpg']);

      remote.failOn.clear();
      expect(await repo.moveLocalPhotos(5), 2);
      expect(await LegacyCarPhotoStore.list(5), isEmpty);
    });

    test('server rad etgan (chegara) va telefonda yo‘q fayllar tashlab yuboriladi', () async {
      await LegacyCarPhotoStore.save(5, ['/a.jpg', '/gone.jpg', '/b.jpg']);
      remote.failOn['/a.jpg'] = const ValidationException('limit', code: 'CAR_PHOTO_LIMIT');
      remote.failOn['/gone.jpg'] = StateError('fayl yo‘q');
      expect(await repo.moveLocalPhotos(5), 1);
      expect(remote.uploaded, ['/b.jpg']);
      expect(device.deleted, ['/a.jpg', '/b.jpg']);
      expect(await LegacyCarPhotoStore.list(5), isEmpty);
    });

    test('eski rasm yo‘q — hech narsa qilinmaydi', () async {
      expect(await repo.moveLocalPhotos(9), 0);
      expect(remote.uploaded, isEmpty);
    });
  });
}

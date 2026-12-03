import 'dart:io';

import 'package:avtohisob/core/demo/demo_adapter.dart';
import 'package:avtohisob/core/network/api_client.dart';
import 'package:avtohisob/core/network/api_config.dart';
import 'package:avtohisob/core/network/api_exceptions.dart';
import 'package:avtohisob/core/network/session_events.dart';
import 'package:avtohisob/features/cars/data/datasources/car_photos_remote_data_source.dart';
import 'package:avtohisob/features/cars/data/datasources/inventory_remote_data_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Demo rejim (server manzili bo'sh): rasm yo'llari haqiqiy server kabi ishlaydi — xotirada.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late CarPhotosRemoteDataSource photos;
  late InventoryRemoteDataSource cars;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('avtohisob_car_photos');
    final client = ApiClient(config: ApiConfig(baseUrl: ''), session: SessionEvents(), dio: DemoAdapter.dio(const Duration(seconds: 5)));
    photos = CarPhotosRemoteDataSourceImpl(client);
    cars = InventoryRemoteDataSourceImpl(client);
  });

  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException catch (_) {}
  });

  Future<String> file(String name, List<int> bytes) async {
    final f = File('${tmp.path}/$name');
    await f.writeAsBytes(bytes);
    return f.path;
  }

  test('yuklash → ro‘yxat → fayl → kartadagi rasm → o‘chirish', () async {
    final car = (await cars.getCars()).first;
    final a = await photos.addPhoto(car.id, await file('a.jpg', [1, 2, 3]));
    final b = await photos.addPhoto(car.id, await file('b.jpg', [4, 5]));
    expect(a.position, 0);
    expect(b.position, 1);

    final list = await photos.getPhotos(car.id);
    expect(list.map((p) => p.id), [a.id, b.id]);
    expect(await photos.getImage(car.id, b.id), [4, 5]);

    final listed = (await cars.getCars()).firstWhere((c) => c.id == car.id);
    expect(listed.coverPhotoId, a.id);
    expect(listed.photoCount, 2);

    await photos.deletePhoto(car.id, a.id);
    final after = (await cars.getCars()).firstWhere((c) => c.id == car.id);
    expect(after.coverPhotoId, b.id);
    expect(after.photoCount, 1);
  });

  test('9-rasm rad etiladi (CAR_PHOTO_LIMIT)', () async {
    final car = (await cars.getCars()).first;
    final path = await file('x.jpg', [9]);
    for (var i = 0; i < 8; i++) {
      await photos.addPhoto(car.id, path);
    }
    await expectLater(
      photos.addPhoto(car.id, path),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', 'CAR_PHOTO_LIMIT')),
    );
  });

  test('yo‘q rasm — 404', () async {
    final car = (await cars.getCars()).first;
    await expectLater(photos.getImage(car.id, 'yoq'), throwsA(isA<NotFoundException>()));
  });
}

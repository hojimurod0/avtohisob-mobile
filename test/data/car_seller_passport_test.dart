import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:avtosavdo/core/error/app_failure.dart';
import 'package:avtosavdo/core/events/data_changes.dart';
import 'package:avtosavdo/core/network/api_client.dart';
import 'package:avtosavdo/core/network/api_config.dart';
import 'package:avtosavdo/core/network/session_events.dart';
import 'package:avtosavdo/features/cars/data/datasources/inventory_remote_data_source.dart';
import 'package:avtosavdo/features/cars/data/repositories/remote_inventory_repository.dart';
import 'package:avtosavdo/features/cars/domain/entities/car.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Soxta server: so'rovlarni yozib boradi, [handler] javobini qaytaradi.
class _Server implements HttpClientAdapter {
  _Server(this.handler);

  final Object? Function(RequestOptions o) handler;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    return ResponseBody.fromString(
      // Serverning haqiqiy konverti: { success, message, data, error }.
      jsonEncode({'success': true, 'message': 'OK', 'data': handler(options), 'error': null}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _uuid = 'e79e6040-410c-43a0-8012-14ebaf3d01fb';

Map<String, Object?> _carJson({Map<String, Object?> extra = const {}}) => {
  'id': _uuid,
  'model': 'Cobalt',
  'year': 2024,
  'plate': '01A777AA',
  'price': 11000,
  'status': 'stock',
  'note': '',
  'seller_name': 'Azizbek',
  'seller_phone': '+998901234567',
  ...extra,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late _Server server;
  late RemoteInventoryRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('avtosavdo_passport');
    server = _Server((o) => _carJson());
    final config = ApiConfig(baseUrl: 'http://test/api/v1');
    Dio fake() => Dio(BaseOptions(baseUrl: config.baseUrl))..httpClientAdapter = server;
    final client = ApiClient(config: config, session: SessionEvents(), dio: fake(), refreshDio: fake());
    repo = RemoteInventoryRepository(remote: InventoryRemoteDataSourceImpl(client), changes: DataChanges());
  });

  // Windows'da fayl hali qulfda bo'lishi mumkin — vaqtinchalik papka qolsa ham test yiqilmasin.
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException catch (_) {}
  });

  Future<String> photo(String name) async {
    final f = File('${tmp.path}/$name');
    await f.writeAsBytes(List.filled(64, 7));
    return f.path;
  }

  test('yangi mashina: pasport maydonlari POST /cars da, rasmlar /cars/:id/passport-photo[-back] ga', () async {
    final front = await photo('front.jpg');
    final back = await photo('back.jpg');
    final car = Car(
      model: 'Cobalt',
      year: 2024,
      plate: '01 A 777 AA',
      price: 11000,
      sellerName: 'Azizbek',
      sellerPhone: '+998 90 123 45 67',
      sellerPassportNumber: 'AD1234567',
      sellerPassportPinfl: '50208037340059',
      sellerPassportPhoto: front,
      sellerPassportPhotoBack: back,
      createdAt: DateTime(2026, 10, 30),
    );

    await repo.addCar(car);

    expect(server.requests.map((r) => '${r.method} ${r.path}').toList(), [
      'POST /cars',
      'POST /cars/$_uuid/passport-photo',
      'POST /cars/$_uuid/passport-photo-back',
    ]);
    final body = server.requests.first.data as Map;
    expect(body['seller_name'], 'Azizbek');
    expect(body['seller_phone'], '+998901234567');
    expect(body['seller_passport'], 'AD1234567');
    expect(body['seller_pinfl'], '50208037340059');
    // Rasm yo'li JSON da yuborilmaydi — alohida multipart.
    expect(body.keys.where((k) => '$k'.contains('photo')), isEmpty);

    for (final r in server.requests.skip(1)) {
      final form = r.data as FormData;
      expect(form.files.single.key, 'photo');
    }
  });

  test('pasport kiritilmasa — maydonlar yuborilmaydi, rasm yuklanmaydi', () async {
    await repo.addCar(Car(model: 'Nexia', year: 2019, plate: '01 A 777 AA', price: 1, createdAt: DateTime(2026)));
    expect(server.requests.length, 1);
    final body = server.requests.single.data as Map;
    expect(body.containsKey('seller_passport'), isFalse);
    expect(body.containsKey('seller_pinfl'), isFalse);
  });

  test('serverdagi rasm o‘qiladi va tahrirda qayta yuklanmaydi', () async {
    server = _Server(
      (o) => o.method == 'GET'
          ? [
              _carJson(
                extra: {
                  'seller_passport': 'AD1234567',
                  'seller_pinfl': '50208037340059',
                  'seller_passport_photo': '/cars/$_uuid/passport-photo',
                  'seller_passport_photo_back': '/cars/$_uuid/passport-photo-back',
                },
              ),
            ]
          : _carJson(),
    );
    final config = ApiConfig(baseUrl: 'http://test/api/v1');
    Dio fake() => Dio(BaseOptions(baseUrl: config.baseUrl))..httpClientAdapter = server;
    repo = RemoteInventoryRepository(
      remote: InventoryRemoteDataSourceImpl(ApiClient(config: config, session: SessionEvents(), dio: fake(), refreshDio: fake())),
      changes: DataChanges(),
    );

    final car = (await repo.getCars()).single;
    expect(car.sellerPassportNumber, 'AD1234567');
    expect(car.sellerPassportPinfl, '50208037340059');
    expect(car.sellerPassportPhoto, '/cars/$_uuid/passport-photo');
    expect(car.sellerPassportPhotoBack, '/cars/$_uuid/passport-photo-back');

    server.requests.clear();
    await repo.updateCar(car.copyWith(price: 12000));
    expect(server.requests.map((r) => '${r.method} ${r.path}').toList(), ['PUT /cars/$_uuid']);
  });

  test('rasm yuklanmasa ham mashina saqlanadi', () async {
    final front = await photo('front.jpg');
    server = _Server((o) => o.path.contains('passport-photo') ? throw const SocketException('internet yo‘q') : _carJson());
    final config = ApiConfig(baseUrl: 'http://test/api/v1');
    Dio fake() => Dio(BaseOptions(baseUrl: config.baseUrl))..httpClientAdapter = server;
    repo = RemoteInventoryRepository(
      remote: InventoryRemoteDataSourceImpl(ApiClient(config: config, session: SessionEvents(), dio: fake(), refreshDio: fake())),
      changes: DataChanges(),
    );

    final id = await repo.addCar(
      Car(model: 'Cobalt', year: 2024, plate: '01 A 777 AA', price: 1, sellerPassportPhoto: front, createdAt: DateTime(2026)),
    );
    expect(id, isNonZero);
    // Foydalanuvchiga "rasm yuklanmadi" deb aytiladi; mashina sahifasidan qayta yuklash ham xatoni ko'rsatadi.
    expect(repo.sellerPhotosPending(id), isTrue);
    await expectLater(repo.setSellerPassportPhoto(carId: id, path: front), throwsA(isA<AppFailure>()));
  });

  test('mashina sahifasidan: pasport raqamlari PUT /cars/:id ga, bo‘sh satr — o‘chirish', () async {
    final id = await repo.addCar(Car(model: 'Cobalt', year: 2024, plate: '01 A 777 AA', price: 1, createdAt: DateTime(2026)));
    server.requests.clear();
    await repo.updateSellerPassportIds(carId: id, number: 'AD1234567', pinfl: '');
    final r = server.requests.single;
    expect('${r.method} ${r.path}', 'PUT /cars/$_uuid');
    expect(r.data, {'seller_passport': 'AD1234567', 'seller_pinfl': ''});
  });

  test('tahrirda pasport o‘chirilsa — bo‘sh satr yuboriladi', () async {
    final id = await repo.addCar(Car(model: 'Cobalt', year: 2024, plate: '01 A 777 AA', price: 1, createdAt: DateTime(2026)));
    server.requests.clear();
    await repo.updateCar(Car(id: id, model: 'Cobalt', year: 2024, plate: '01 A 777 AA', price: 1, createdAt: DateTime(2026)));
    final body = server.requests.single.data as Map;
    expect(body['seller_passport'], '');
    expect(body['seller_pinfl'], '');
  });
}

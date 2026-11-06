import 'dart:convert';
import 'dart:typed_data';

import 'package:avtosavdo/core/network/api_client.dart';
import 'package:avtosavdo/core/network/api_config.dart';
import 'package:avtosavdo/core/network/api_exceptions.dart';
import 'package:avtosavdo/core/network/session_events.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Soxta server: har bir so'rovni [handler] ga beradi, javobni JSON qilib qaytaradi.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final (int, Object?) Function(RequestOptions o) handler;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    final (status, body) = handler(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> ok(Object? data) => {'success': true, 'message': 'OK', 'data': data, 'error': null};

Map<String, dynamic> fail(String message, {String? code, List<String>? details}) => {
  'success': false,
  'message': message,
  'data': null,
  'error': {'code': code, 'details': details},
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ApiConfig config;
  late SessionEvents session;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    config = ApiConfig(baseUrl: 'http://test/api/v1/');
    session = SessionEvents();
  });

  ApiClient client(FakeAdapter adapter) {
    Dio fake() => Dio(BaseOptions(baseUrl: config.baseUrl))..httpClientAdapter = adapter;
    // Asosiy so'rovlar ham, token yangilash ham shu soxta serverga boradi.
    return ApiClient(config: config, session: session, dio: fake(), refreshDio: fake());
  }

  test('baseUrl oxiridagi / olib tashlanadi, standart rejim — server', () {
    expect(config.baseUrl, 'http://test/api/v1');
    expect(ApiConfig().isRemoteEnabled, isTrue);
  });

  test('{success, data} konvertidan faqat data qaytadi va token yuboriladi', () async {
    await config.tokens.save(accessToken: 'A1', refreshToken: 'R1');
    final adapter = FakeAdapter((o) => (200, ok({'id': 5})));
    final data = await client(adapter).get('/cars/5');
    expect(data, {'id': 5});
    expect(adapter.requests.single.headers['Authorization'], 'Bearer A1');
  });

  test('login so‘roviga token qo‘shilmaydi', () async {
    await config.tokens.save(accessToken: 'A1');
    final adapter = FakeAdapter((o) => (200, ok({'id': 1})));
    await client(adapter).post('/auth/login', body: {'phone': '+998940090356', 'password': '7777'});
    expect(adapter.requests.single.headers.containsKey('Authorization'), isFalse);
  });

  test('400 validatsiya xatosi: o‘zbekcha xabar va tafsilotlar', () async {
    final adapter = FakeAdapter(
      (o) => (400, fail('Validatsiya xatoligi', code: 'BADREQUESTEXCEPTION', details: ['Parol aynan 4 xonali raqam (PIN) boʻlishi kerak'])),
    );
    await expectLater(
      client(adapter).post('/auth/login', body: {}),
      throwsA(
        isA<ValidationException>()
            .having((e) => e.code, 'code', 'BADREQUESTEXCEPTION')
            .having((e) => e.displayMessage, 'displayMessage', 'Parol aynan 4 xonali raqam (PIN) boʻlishi kerak'),
      ),
    );
  });

  test('409 → ConflictException, 403 → ForbiddenException', () async {
    await expectLater(
      client(FakeAdapter((o) => (409, fail('Bu mashina allaqachon sotilgan')))).post('/sales'),
      throwsA(isA<ConflictException>().having((e) => e.message, 'message', 'Bu mashina allaqachon sotilgan')),
    );
    await expectLater(client(FakeAdapter((o) => (403, fail('Faqat owner')))).post('/payments/1/void'), throwsA(isA<ForbiddenException>()));
  });

  test('401 → refresh → so‘rov yangi token bilan qayta yuboriladi', () async {
    await config.tokens.save(accessToken: 'OLD', refreshToken: 'R1');
    var carsCalls = 0;
    final adapter = FakeAdapter((o) {
      if (o.path.endsWith('/auth/refresh')) {
        expect(o.data, {'refresh_token': 'R1'});
        return (200, ok({'access_token': 'NEW', 'refresh_token': 'R2'}));
      }
      carsCalls++;
      return o.headers['Authorization'] == 'Bearer NEW' ? (200, ok([])) : (401, fail('Unauthorized'));
    });
    final api = client(adapter);

    final data = await api.get('/cars');
    expect(data, isEmpty);
    expect(carsCalls, 2);
    expect(config.tokens.accessToken, 'NEW');
    expect(config.tokens.refreshToken, 'R2');
  });

  test('refresh ham o‘tmasa: tokenlar o‘chadi va sessiya tugagani xabar qilinadi', () async {
    await config.tokens.save(accessToken: 'OLD', refreshToken: 'BAD');
    final adapter = FakeAdapter((o) => (401, fail('Unauthorized')));
    final api = client(adapter);
    var expired = 0;
    session.expired.listen((_) => expired++);

    await expectLater(api.get('/cars'), throwsA(isA<UnauthorizedException>()));
    await Future<void>.delayed(Duration.zero);
    expect(expired, 1);
    expect(config.tokens.hasSession, isFalse);
  });

  test('refresh paytida server ishlamasa (500): sessiya yopilmaydi, tarmoq xatosi qaytadi', () async {
    await config.tokens.save(accessToken: 'OLD', refreshToken: 'R1');
    final adapter = FakeAdapter((o) => o.path.endsWith('/auth/refresh') ? (503, fail('Service Unavailable')) : (401, fail('Unauthorized')));
    final api = client(adapter);
    var expired = 0;
    session.expired.listen((_) => expired++);

    await expectLater(api.get('/cars'), throwsA(isA<NetworkException>()));
    await Future<void>.delayed(Duration.zero);
    expect(expired, 0);
    expect(config.tokens.accessToken, 'OLD');
    expect(config.tokens.refreshToken, 'R1');
  });

  test('getAll hamma sahifalarni yig‘adi', () async {
    final adapter = FakeAdapter((o) {
      final page = o.queryParameters['page'] as int;
      return (
        200,
        ok({
          'data': [
            {'id': page * 10 + 1},
            {'id': page * 10 + 2},
          ],
          'meta': {'page': page, 'limit': 2, 'total': 6, 'total_pages': 3},
        }),
      );
    });
    final items = await client(adapter).getAll('/cars', query: {'status': 'all'});
    expect(items.map((e) => e['id']), [11, 12, 21, 22, 31, 32]);
    expect(adapter.requests.first.queryParameters['status'], 'all');
  });

  test('internet yo‘q → NetworkException', () {
    final err = DioException(
      requestOptions: RequestOptions(path: '/cars'),
      type: DioExceptionType.connectionError,
    );
    expect(ApiClient.mapError(err), isA<NetworkException>());
  });
}

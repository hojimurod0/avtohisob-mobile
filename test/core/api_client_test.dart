import 'dart:convert';
import 'dart:typed_data';

import 'package:avtohisob/core/network/api_client.dart';
import 'package:avtohisob/core/network/api_config.dart';
import 'package:avtohisob/core/network/api_exceptions.dart';
import 'package:avtohisob/core/network/offline_cache.dart';
import 'package:avtohisob/core/network/session_events.dart';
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

/// Internet yo'q: har bir so'rov ulanish xatosi bilan tugaydi.
class DownAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      throw DioException(requestOptions: options, type: DioExceptionType.connectionError);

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
    await OfflineCache.clear();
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

  test('422 (masalan, eski serverning STAFF_LIMIT_REACHED) — server xabari o‘zgarmay ko‘rsatiladi', () async {
    await expectLater(
      client(FakeAdapter((o) => (422, fail('Xodimlar soni chegarasiga yetildi', code: 'STAFF_LIMIT_REACHED')))).post('/staff'),
      throwsA(isA<ValidationException>().having((e) => e.displayMessage, 'displayMessage', 'Xodimlar soni chegarasiga yetildi')),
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

  test('getAll 200 sahifadan oshsa jim kesmaydi — TOO_MANY_RECORDS', () async {
    final adapter = FakeAdapter((o) {
      final page = o.queryParameters['page'] as int;
      return (
        200,
        ok({
          'data': [
            {'id': page},
          ],
          'meta': {'page': page, 'total_pages': 250},
        }),
      );
    });
    await expectLater(
      client(adapter).getAll('/sales'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'TOO_MANY_RECORDS').having((e) => e.message, 'message', contains('juda ko‘p'))),
    );
    expect(adapter.requests.length, ApiClient.maxPages);
  });

  DioException tooMany(Map<String, dynamic> body, {String? retryAfter}) {
    final o = RequestOptions(path: '/auth/login');
    return DioException(
      requestOptions: o,
      type: DioExceptionType.badResponse,
      response: Response<dynamic>(
        requestOptions: o,
        statusCode: 429,
        data: body,
        headers: Headers.fromMap({
          if (retryAfter != null) 'retry-after': [retryAfter],
        }),
      ),
    );
  }

  test('429 umumiy chegara: inglizcha xabar o‘rniga o‘zbekcha, Retry-After soniyasi bilan', () {
    final e = ApiClient.mapError(tooMany(fail('ThrottlerException: Too Many Requests'), retryAfter: '42')) as TooManyRequestsException;
    expect(e.message, 'So‘rovlar juda ko‘p. 42 soniyadan keyin qayta urinib ko‘ring');
    expect(e.retryAfter, 42);
  });

  test('429 TOO_MANY_ATTEMPTS: server matni, kod va retry_after (sarlavha bilan kattasi)', () {
    final body = {
      'success': false,
      'message': 'Juda ko‘p xato urinish. Bu raqamga kirish 1 soatga bloklandi',
      'error': {'code': 'TOO_MANY_ATTEMPTS', 'retry_after': 3600},
    };
    final e = ApiClient.mapError(tooMany(body, retryAfter: '3599')) as TooManyRequestsException;
    expect(e.message, contains('1 soatga bloklandi'));
    expect(e.code, 'TOO_MANY_ATTEMPTS');
    expect(e.retryAfter, 3600);
  });

  test('waitText: soniya, daqiqa, soat', () {
    expect(waitText(5), '5 soniya');
    expect(waitText(61), '2 daqiqa');
    expect(waitText(3600), '1 soat');
    expect(rateLimitText(null), 'So‘rovlar juda ko‘p. Birozdan keyin qayta urinib ko‘ring');
  });

  test('internet yo‘q → NetworkException', () {
    final err = DioException(
      requestOptions: RequestOptions(path: '/cars'),
      type: DioExceptionType.connectionError,
    );
    expect(ApiClient.mapError(err), isA<NetworkException>());
  });

  test('internet yo‘q bo‘lsa GET oxirgi muvaffaqiyatli javobni qaytaradi, nusxa bo‘lmasa — xato', () async {
    await config.tokens.save(accessToken: 'A1', refreshToken: 'R1');
    final online = client(FakeAdapter((o) => (200, ok([{'id': 7, 'title': 'Ta’mir'}]))));
    expect(await online.get('/cars/7/expenses'), [
      {'id': 7, 'title': 'Ta’mir'},
    ]);

    final down = ApiClient(config: config, session: session, dio: Dio(BaseOptions(baseUrl: config.baseUrl))..httpClientAdapter = DownAdapter());
    // Oldin yuklangan yo'l: nusxadan.
    expect(await down.get('/cars/7/expenses'), [
      {'id': 7, 'title': 'Ta’mir'},
    ]);
    // Hech qachon yuklanmagan yo'l: xato.
    await expectLater(down.get('/cars/8/expenses'), throwsA(isA<NetworkException>()));
  });
}

import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:dio/dio.dart';

import '../demo/demo_adapter.dart';
import 'package:flutter/foundation.dart';

import './api_config.dart';
import './offline_cache.dart';
import './api_exceptions.dart';
import './auth_interceptor.dart';
import './session_events.dart';

/// Backend REST mijozi (Dio).
///
/// - Server javobi `{ success, message, data, error }` — metodlar faqat `data` ni qaytaradi.
/// - Xatolar turlangan [ApiException] larga aylantiriladi (o'zbekcha `message` bilan).
/// - Token va 401 da avtomatik yangilash [AuthInterceptor] da.
class ApiClient {
  /// [refreshDio] — testlar uchun (token yangilash so'rovini alohida mijoz yuboradi).
  ApiClient({required this.config, required SessionEvents session, Dio? dio, Dio? refreshDio})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: config.baseUrl,
              connectTimeout: config.timeout,
              receiveTimeout: config.timeout,
              sendTimeout: config.timeout,
              headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
            ),
          ) {
    this.dio.interceptors.add(AuthInterceptor(config: config, dio: this.dio, session: session, refreshDio: refreshDio));
    this.dio.interceptors.add(RateLimitRetryInterceptor(this.dio));
    // Log faqat debug rejimda: release'da tezlik va maxfiylik uchun o'chiq.
    if (kDebugMode) this.dio.interceptors.add(const ApiLoggingInterceptor());
  }

  final ApiConfig config;
  final Dio dio;

  /// Demo rejim: so'rovlar tarmoqqa chiqmaydi, ilova ichidagi namunaviy serverga boradi.
  bool get isDemo => dio.httpClientAdapter is DemoAdapter;

  /// GET so'rov. Internet yo'q bo'lsa — oxirgi muvaffaqiyatli javob telefondagi nusxadan qaytariladi ([OfflineCache]).
  Future<dynamic> get(String path, {Map<String, dynamic>? query, bool cache = true}) async {
    final useCache = cache && !isDemo && !path.startsWith('/auth/');
    final key = 'GET $path?${query ?? const {}}';
    try {
      final data = await _send(() => dio.get<dynamic>(path, queryParameters: query));
      if (useCache) unawaited(OfflineCache.saveRaw(key, data));
      return data;
    } on NetworkException {
      if (!useCache) rethrow;
      final cached = await OfflineCache.loadRaw(key);
      if (cached == null) rethrow;
      return cached;
    }
  }

  Future<dynamic> post(String path, {Object? body, Map<String, dynamic>? query, Map<String, String>? headers}) => _send(
    () => dio.post<dynamic>(
      path,
      data: body ?? const <String, dynamic>{},
      queryParameters: query,
      options: headers == null ? null : Options(headers: headers),
    ),
  );

  Future<dynamic> put(String path, {Object? body}) => _send(() => dio.put<dynamic>(path, data: body ?? const <String, dynamic>{}));

  Future<dynamic> patch(String path, {Object? body}) => _send(() => dio.patch<dynamic>(path, data: body ?? const <String, dynamic>{}));

  /// Fayl yuklash (multipart/form-data). Dio chegarani (boundary) o'zi qo'yadi.
  Future<dynamic> upload(String path, {required FormData form}) => _send(() => dio.post<dynamic>(path, data: form));

  Future<dynamic> delete(String path) => _send(() => dio.delete<dynamic>(path));

  /// Sahifalangan ro'yxatning hamma sahifasini yig'ib qaytaradi.
  /// Javob `[...]` yoki `{ data: [...], meta: { page, total_pages } }` bo'lishi mumkin.
  ///
  /// Internet bo'lmasa — oxirgi muvaffaqiyatli javob telefondagi nusxadan qaytariladi ([OfflineCache]).
  ///
  Future<List<Map<String, dynamic>>> getAll(String path, {Map<String, dynamic>? query}) async {
    final cacheKey = '$path?${query ?? const {}}';
    try {
      final items = await _getAllLive(path, query: query, limit: pageLimit);
      await OfflineCache.save(cacheKey, items);
      return items;
    } on NetworkException {
      final cached = await OfflineCache.load(cacheKey);
      if (cached == null) rethrow;
      return cached;
    }
  }

  /// Server bir sahifada ko'pi bilan 500 ta yozuv beradi (v1.5.0).
  static const pageLimit = 500;

  /// Ko'pi bilan shuncha sahifa (100 000 yozuv): undan ko'pi jim kesilmaydi — aniq xato.
  static const maxPages = 200;

  Future<List<Map<String, dynamic>>> _getAllLive(String path, {Map<String, dynamic>? query, required int limit}) async {
    final items = <Map<String, dynamic>>[];
    var page = 1;
    while (true) {
      final data = await get(path, query: {...?query, 'page': page, 'limit': limit}, cache: false);
      final list = extractList(data);
      items.addAll(list);
      final meta = data is Map ? data['meta'] : null;
      final totalPages = meta is Map ? int.tryParse('${meta['total_pages'] ?? meta['totalPages'] ?? ''}') : null;
      if (totalPages == null || page >= totalPages || list.isEmpty) break;
      if (page >= maxPages) throw ApiException(tooManyRecordsText(maxPages * limit), code: 'TOO_MANY_RECORDS');
      page++;
    }
    return items;
  }

  /// `data` ichidan ro'yxatni ajratadi.
  static List<Map<String, dynamic>> extractList(dynamic data) {
    final raw = data is List
        ? data
        : data is Map && data['data'] is List
        ? data['data'] as List
        : data is Map && data['items'] is List
        ? data['items'] as List
        : const [];
    return raw.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// `data` ichidan obyektni ajratadi.
  static Map<String, dynamic> extractMap(dynamic data) => data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

  Future<dynamic> _send(Future<Response<dynamic>> Function() request) async {
    if (!config.isConfigured && !isDemo) {
      throw const NetworkException('Server manzili sozlanmagan. Ilovani env/prod.json bilan qayta yig‘ing');
    }
    try {
      final response = await request();
      return unwrap(response.data);
    } on DioException catch (e) {
      throw mapError(e);
    }
  }

  /// `{ success, data }` konvertidan `data` ni oladi; konvert bo'lmasa javobning o'zi.
  static dynamic unwrap(dynamic body) {
    if (body is Map && body.containsKey('success') && body.containsKey('data')) {
      if (body['success'] == false) {
        throw ApiException(body['message']?.toString() ?? 'Xatolik yuz berdi', details: _details(body));
      }
      return body['data'];
    }
    return body;
  }

  static List<String> _details(Map<dynamic, dynamic> body) {
    final error = body['error'];
    final raw = (error is Map ? error['details'] : null) ?? body['errors'];
    if (raw is List) return raw.map((e) => e.toString()).toList();
    if (raw is String) return [raw];
    return const [];
  }

  static ApiException mapError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const NetworkException('Server javob bermadi. Internetni tekshirib, qayta urinib ko‘ring');
      case DioExceptionType.connectionError:
        return const NetworkException();
      default:
        break;
    }
    final res = e.response;
    if (res == null) return const NetworkException();
    final body = res.data;
    final map = body is Map ? body : const {};
    final error = map['error'];
    final code = error is Map ? error['code']?.toString() : null;
    final details = _details(map);
    final message = map['message']?.toString() ?? '';
    final status = res.statusCode ?? 0;

    switch (status) {
      case 400:
      case 422:
        return ValidationException(
          message.isEmpty ? 'Ma‘lumotlar noto‘g‘ri kiritildi' : message,
          statusCode: status,
          code: code,
          details: details,
        );
      case 401:
        return UnauthorizedException(message.isEmpty ? 'Tizimga qayta kirish talab qilinadi.' : message, code, details);
      case 403:
        if (code == 'FORBIDDEN_FOR_STAFF') return const ForbiddenException(forbiddenForStaffText, 'FORBIDDEN_FOR_STAFF');
        return ForbiddenException(message.isEmpty ? 'Bu amalni bajarish uchun ruxsat yo‘q.' : message, code);
      case 404:
        return NotFoundException(message.isEmpty ? 'Ma‘lumot topilmadi.' : message);
      case 409:
        return ConflictException(message.isEmpty ? 'Amalni bajarib bo‘lmadi' : message, code: code);
      case 429:
        final retryAfter = retryAfterOf(res, error is Map ? error['retry_after'] : null);
        // PIN bloki (`TOO_MANY_ATTEMPTS`) tayyor o'zbekcha matn bilan keladi; umumiy throttle xabari inglizcha.
        final own = message.isNotEmpty && (code == 'TOO_MANY_ATTEMPTS' || message.toLowerCase().contains('juda ko'));
        return TooManyRequestsException(own ? message : rateLimitText(retryAfter), code, retryAfter);
    }
    if (status >= 500) {
      return ServerException(message.isEmpty ? 'Serverda nosozlik yuz berdi. Birozdan so‘ng qayta urinib ko‘ring.' : message);
    }
    return ApiException(message.isEmpty ? 'Xatolik yuz berdi ($status)' : message, statusCode: status, code: code, details: details);
  }
}

/// 429 javobidan kutish vaqti (soniya): `Retry-After` sarlavhasi va `error.retry_after` dan kattasi; yo'q bo'lsa null.
int? retryAfterOf(Response<dynamic> res, [Object? bodyValue]) {
  final header = int.tryParse(res.headers.value('retry-after')?.trim() ?? '') ?? 0;
  final body = bodyValue is num ? bodyValue.ceil() : int.tryParse('${bodyValue ?? ''}') ?? 0;
  final seconds = header > body ? header : body;
  return seconds > 0 ? seconds : null;
}

/// Backend bilan aloqani konsol va logcatda chiroyli, to'liq ko'rsatuvchi interceptor.
class ApiLoggingInterceptor extends Interceptor {
  const ApiLoggingInterceptor();

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra['_req_time'] = DateTime.now().millisecondsSinceEpoch;
    final method = options.method;
    final uri = options.uri;
    final q = options.queryParameters.isNotEmpty ? ' | Query: ${options.queryParameters}' : '';
    final b = options.data != null ? '\n📤 Request Body: ${_pretty(options.data)}' : '';
    _print('🚀 [API REQ] $method $uri$q$b');
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    final method = response.requestOptions.method;
    final path = response.requestOptions.path;
    final status = response.statusCode;
    final start = response.requestOptions.extra['_req_time'] as int?;
    final ms = start != null ? ' (${DateTime.now().millisecondsSinceEpoch - start}ms)' : '';
    final data = response.data;
    final summary = _summarize(data);

    _print('✅ [API RES $status]$ms $method $path -> $summary');
    _print('📥 [API DATA] $method $path:\n${_pretty(data)}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final method = err.requestOptions.method;
    final path = err.requestOptions.path;
    final status = err.response?.statusCode ?? 'TIMEOUT/FAIL';
    final errData = err.response?.data;
    _print('❌ [API ERR $status] $method $path -> ${err.message}');
    if (errData != null) {
      _print('⚠️ [API ERR BODY] $method $path:\n${_pretty(errData)}');
    }
    handler.next(err);
  }

  static void _print(String text) {
    developer.log(text, name: 'API');
    debugPrint(text);
  }

  static String _summarize(dynamic data) {
    if (data is Map) {
      final inner = data['data'];
      if (inner is List) {
        return '${inner.length} ta element keldi';
      }
      if (inner is Map) {
        return 'Obyekt (${inner.keys.take(4).join(', ')}...)';
      }
      final msg = data['message']?.toString() ?? '';
      return msg.isNotEmpty ? msg : 'Muvaffaqiyatli';
    }
    if (data is List) {
      return '${data.length} ta element keldi';
    }
    return data?.toString() ?? '';
  }

  static const _secretKeys = {
    'password',
    'old_password',
    'new_password',
    'pin',
    'old_pin',
    'new_pin',
    'token',
    'access_token',
    'refresh_token',
    'device_token',
  };
  static const _maxLogChars = 3000;

  /// Parol va tokenlar logga yozilmaydi.
  static dynamic _redact(dynamic data) {
    if (data is Map) {
      return {for (final e in data.entries) e.key: _secretKeys.contains(e.key) ? '***' : _redact(e.value)};
    }
    if (data is List) return data.map(_redact).toList();
    return data;
  }

  static String _pretty(dynamic data) {
    if (data == null) return 'null';
    // Rasm baytlari (pasport rasmi) logga yozilmaydi — faqat hajmi.
    if (data is List<int>) return '[${data.length} bayt]';
    String text;
    try {
      final safe = _redact(data);
      text = (safe is Map || safe is List) ? const JsonEncoder.withIndent('  ').convert(safe) : safe.toString();
    } catch (_) {
      text = data.toString();
    }
    return text.length > _maxLogChars ? '${text.substring(0, _maxLogChars)}\n… (${text.length} belgi, qisqartirildi)' : text;
  }
}

/// Server daqiqasiga 100 ta so'rov chegarasi bor: 429 kelsa, GET so'rov
/// `Retry-After` (yoki `x-ratelimit-reset`, ko'pi bilan [maxWait]) kutib [maxRetries] martagacha qayta yuboriladi —
/// ma'lumot ko'p bo'lib sahifalar ko'payganda ham ro'yxat yarmida uzilib qolmaydi.
class RateLimitRetryInterceptor extends Interceptor {
  RateLimitRetryInterceptor(this._dio);

  final Dio _dio;
  static const _retriesKey = 'rate_limit_retries';
  static const maxRetries = 3;
  static const maxWait = Duration(seconds: 20);

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final o = err.requestOptions;
    final retries = (o.extra[_retriesKey] as int?) ?? 0;
    if (err.response?.statusCode != 429 || o.method != 'GET' || retries >= maxRetries) return handler.next(err);
    final reset = retryAfterOf(err.response!) ?? int.tryParse(err.response?.headers.value('x-ratelimit-reset') ?? '') ?? 2;
    // Uzoq blok (masalan, daqiqalab) — kutib o'tirmaymiz, xato ekranga chiqadi va blok o'zi keyinroq qayta yuklaydi.
    if (reset > maxWait.inSeconds) return handler.next(err);
    await Future<void>.delayed(Duration(seconds: reset.clamp(1, maxWait.inSeconds)));
    try {
      o.extra[_retriesKey] = retries + 1;
      handler.resolve(await _dio.fetch<dynamic>(o));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}

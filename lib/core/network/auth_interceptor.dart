import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import './api_config.dart';
import './api_endpoints.dart';
import './session_events.dart';

/// Har bir so'rovga `Authorization: Bearer <token>` qo'shadi.
/// 401 kelsa — refresh token bilan bir marta yangi token oladi va so'rovni qaytaradi.
/// Bir vaqtda bir nechta so'rov 401 olsa ham, refresh faqat bir marta chaqiriladi.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.config, required this.dio, required this.session, Dio? refreshDio})
    : _refreshDio =
          refreshDio ??
          Dio(
            BaseOptions(
              baseUrl: config.baseUrl,
              connectTimeout: config.timeout,
              receiveTimeout: config.timeout,
              headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
            ),
          );

  final ApiConfig config;
  final Dio dio;
  final SessionEvents session;
  final Dio _refreshDio;

  Future<String?>? _refreshing;

  static const _retriedKey = 'auth_retried';
  static const _publicPaths = {ApiEndpoints.login, ApiEndpoints.register, ApiEndpoints.refresh};

  bool _isPublic(RequestOptions o) => _publicPaths.any((p) => o.path.endsWith(p));

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = config.tokens.accessToken;
    if (!_isPublic(options) && token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    // Xodim bloklangan (yoki salon yopilgan): refresh qilinmaydi — tokenlar bekor, sabab kirish sahifasida.
    final denied = sessionDeniedReason(err.response?.statusCode, err.response?.data);
    if (denied != null && !_isPublic(options)) {
      await config.tokens.clear();
      session.notifyExpired(denied);
      return handler.next(err);
    }
    final unauthorized = err.response?.statusCode == 401;
    if (!unauthorized || _isPublic(options) || options.extra[_retriedKey] == true) {
      return handler.next(err);
    }

    final String? fresh;
    try {
      fresh = await (_refreshing ??= _refresh().whenComplete(() => _refreshing = null));
    } on _RefreshUnavailable catch (e) {
      // Internet yo'q yoki server vaqtincha ishlamayapti: sessiya yopilmaydi, tarmoq xatosi qaytadi
      // (ro'yxatlar telefondagi nusxadan ko'rsatiladi, internet qaytgach hammasi davom etadi).
      return handler.next(
        DioException(requestOptions: options, type: DioExceptionType.connectionError, error: e.cause, message: e.toString()),
      );
    }
    if (fresh == null) {
      await config.tokens.clear();
      session.notifyExpired();
      return handler.next(err);
    }

    try {
      options.extra[_retriedKey] = true;
      options.headers['Authorization'] = 'Bearer $fresh';
      final response = await dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  /// Yangi access token qaytaradi yoki null (server refresh tokenni rad etdi — qayta kirish kerak).
  /// Tarmoq / server xatosida [_RefreshUnavailable] tashlaydi: bunda sessiya yopilmasligi kerak.
  Future<String?> _refresh() async {
    final refresh = config.tokens.refreshToken;
    if (refresh == null || refresh.isEmpty) return null;
    try {
      final res = await _refreshDio.post<dynamic>(ApiEndpoints.refresh, data: {'refresh_token': refresh});
      final body = res.data;
      final data = body is Map && body['data'] is Map ? body['data'] as Map : body as Map?;
      final access = (data?['access_token'] ?? data?['token'])?.toString();
      if (access == null || access.isEmpty) return null;
      await config.tokens.save(accessToken: access, refreshToken: data?['refresh_token']?.toString());
      return access;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      debugPrint('[AuthInterceptor] refresh muvaffaqiyatsiz ($status): ${e.type}');
      if (status == 400 || status == 401 || status == 403) return null;
      throw _RefreshUnavailable(e);
    } catch (e) {
      debugPrint('[AuthInterceptor] refresh javobi tushunarsiz: $e');
      return null;
    }
  }
}

/// Ishlab turgan sessiyani darhol yopadigan javob: `401/403 STAFF_BLOCKED`, `403 DEALERSHIP_BLOCKED` /
/// `SUBSCRIPTION_EXPIRED`. Qaytaradi — foydalanuvchiga ko'rsatiladigan sabab, aks holda null.
String? sessionDeniedReason(int? status, Object? body) {
  if (status != 401 && status != 403) return null;
  final error = body is Map ? body['error'] : null;
  final code = error is Map ? error['code']?.toString() : null;
  final isDenied = code == 'STAFF_BLOCKED' || (status == 403 && (code == 'DEALERSHIP_BLOCKED' || code == 'SUBSCRIPTION_EXPIRED'));
  if (!isDenied) return null;
  final message = body is Map ? body['message']?.toString().trim() ?? '' : '';
  if (message.isNotEmpty) return message;
  return switch (code) {
    'STAFF_BLOCKED' => 'Hisobingiz bloklangan. Salon egasiga murojaat qiling',
    'SUBSCRIPTION_EXPIRED' => 'Salon obunasi tugagan. Salon egasiga murojaat qiling',
    _ => 'Salon bloklangan. Salon egasiga murojaat qiling',
  };
}

class _RefreshUnavailable implements Exception {
  const _RefreshUnavailable(this.cause);

  final Object cause;

  @override
  String toString() => 'Serverga ulanib bo‘lmadi. Internetni tekshiring';
}

import 'package:flutter/foundation.dart';

import '../error/app_failure.dart';
import './api_exceptions.dart';

/// Tarmoq xatolarini domen xatosiga ([AppFailure]) aylantiradi:
/// ekranlar faqat [AppFailure.message] ni ko'rsatadi, Dio/HTTP haqida bilmaydi.
///
/// Kutilmagan xatolar (server javobi boshqacha formatda kelsa — TypeError, FormatException)
/// ham tushunarli xabarga aylanadi: aks holda tugmalar "band" holatida qotib qolardi.
Future<T> guardApi<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on AppFailure {
    rethrow;
  } on TooManyRequestsException catch (e) {
    throw AppFailure(e.message, code: e.code, retryAfter: e.retryAfter ?? 0);
  } on ApiException catch (e) {
    throw AppFailure(e.displayMessage, code: e.code);
  } catch (e, st) {
    debugPrint('[API] kutilmagan javob: $e\n$st');
    throw const AppFailure('Server javobini o‘qib bo‘lmadi. Qayta urinib ko‘ring');
  }
}

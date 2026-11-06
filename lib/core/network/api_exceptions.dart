/// Backend API so'rovlarida yuzaga keladigan xatolar.
///
/// Server xatosi formati:
/// `{ "success": false, "message": "...", "error": { "code": "...", "details": [...] } }`
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.code, this.details = const [], this.data});

  /// Foydalanuvchiga ko'rsatiladigan o'zbekcha xabar.
  final String message;
  final int? statusCode;

  /// Server xato kodi, masalan `INVALID_CREDENTIALS`.
  final String? code;

  /// Validatsiya tafsilotlari (har bir maydon xatosi).
  final List<String> details;
  final dynamic data;

  /// Tafsilot bo'lsa, birinchisi umumiy xabardan aniqroq.
  String get displayMessage => details.isNotEmpty ? details.first : message;

  @override
  String toString() => 'ApiException(status: $statusCode, code: $code, message: $message)';
}

/// Internet yo'q yoki server javob bermadi.
class NetworkException extends ApiException {
  const NetworkException([super.message = 'Internet bilan aloqa yo‘q. Aloqani tekshiring.']);
}

/// 401: token eskirgan yoki noto'g'ri login.
class UnauthorizedException extends ApiException {
  const UnauthorizedException([super.message = 'Tizimga qayta kirish talab qilinadi.', String? code, List<String> details = const []])
    : super(statusCode: 401, code: code, details: details);
}

/// 403: ruxsat yo'q (masalan, menejer to'lovni bekor qila olmaydi).
class ForbiddenException extends ApiException {
  const ForbiddenException([super.message = 'Bu amalni bajarish uchun ruxsat yo‘q.', String? code]) : super(statusCode: 403, code: code);
}

/// 404: ma'lumot topilmadi.
class NotFoundException extends ApiException {
  const NotFoundException([super.message = 'Ma’lumot topilmadi.']) : super(statusCode: 404);
}

/// 409: biznes qoida buzildi (mashina allaqachon sotilgan va h.k.).
class ConflictException extends ApiException {
  const ConflictException(super.message, {super.code}) : super(statusCode: 409);
}

/// 400 / 422: kiritilgan ma'lumot xato.
class ValidationException extends ApiException {
  const ValidationException(super.message, {super.statusCode = 422, super.code, super.details});
}

/// 429: juda ko'p urinish.
class TooManyRequestsException extends ApiException {
  const TooManyRequestsException([super.message = 'Juda ko‘p urinish. Birozdan keyin qayta urinib ko‘ring.']) : super(statusCode: 429);
}

/// 500+: server tomonida nosozlik.
class ServerException extends ApiException {
  const ServerException([super.message = 'Serverda nosozlik yuz berdi. Birozdan so‘ng qayta urinib ko‘ring.']) : super(statusCode: 500);
}

class UnexpectedApiException extends ApiException {
  const UnexpectedApiException([super.message = 'Kutilmagan xatolik yuz berdi.']);
}

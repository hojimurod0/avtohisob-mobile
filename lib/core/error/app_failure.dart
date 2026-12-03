/// Foydalanuvchiga ko'rsatiladigan biznes xatosi.
///
/// Use case'lar va repozitoriylar shu turdagi xato tashlaydi, UI esa
/// [message] ni o'zgarishsiz ko'rsatadi.
class AppFailure implements Exception {
  const AppFailure(this.message, {this.code, this.retryAfter});

  final String message;

  /// Server xato kodi (masalan, `TOO_MANY_ATTEMPTS`), bo'lsa.
  final String? code;

  /// 429 da: necha soniyadan keyin qayta urinish mumkin (`Retry-After`); boshqa xatolarda null.
  final int? retryAfter;

  @override
  String toString() => message;
}

/// 429: so'rovlar chegarasi yoki PIN bloki.
bool isRateLimited(Object e) => e is AppFailure && e.retryAfter != null;

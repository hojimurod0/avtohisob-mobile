part of 'auth_bloc.dart';

sealed class AuthEvent {
  const AuthEvent();
}

/// Login formasi yuborildi.
final class AuthLoginSubmitted extends AuthEvent {
  const AuthLoginSubmitted({required this.phone, required this.pin});

  final String phone;
  final String pin;
}

/// Foydalanuvchi "Tizimdan chiqish" ni bosdi.
final class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

/// Ilova qayta ochildi va telefonda sessiya bor — PIN so'ralmaydi.
final class AuthSessionResumed extends AuthEvent {
  const AuthSessionResumed();
}

/// Profilda avtosalon nomi saqlandi: tepadagi nom va SMS imzosi yangilanadi.
final class AuthDealershipRenamed extends AuthEvent {
  const AuthDealershipRenamed(this.name);

  final String name;
}

/// Server sessiyasi tugadi (refresh token ham eskirgan).
final class AuthSessionExpired extends AuthEvent {
  const AuthSessionExpired([this.reason]);

  /// Sabab (masalan, xodim bloklangan); null — odatiy "Sessiya tugadi".
  final String? reason;
}

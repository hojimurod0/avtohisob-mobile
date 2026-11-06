import '../../../../core/error/app_failure.dart';
import '../entities/app_user.dart';
import '../repositories/auth_repository.dart';

/// Telefon raqam va 4 xonali PIN bilan tizimga kirish.
class Login {
  const Login(this._auth);

  final AuthRepository _auth;

  static final _pin = RegExp(r'^\d{4}$');

  Future<AppUser> call({required String phone, required String pin}) {
    var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('998')) digits = digits.substring(3);
    if (digits.length != 9) throw const AppFailure('Telefon raqamini to‘liq kiriting (+998 XX XXX XX XX)');
    if (!_pin.hasMatch(pin)) throw const AppFailure('Parol 4 xonali raqam bo‘lishi kerak');
    return _auth.login(phone: '+998$digits', pin: pin);
  }
}

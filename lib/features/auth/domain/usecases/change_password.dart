import '../../../../core/error/app_failure.dart';
import '../repositories/auth_repository.dart';

/// PIN kodni almashtirish (eski PIN tekshiriladi).
class ChangePassword {
  const ChangePassword(this._auth);

  final AuthRepository _auth;

  static final _pin = RegExp(r'^\d{4}$');

  Future<void> call({required String oldPin, required String newPin}) {
    if (!_pin.hasMatch(newPin)) throw const AppFailure('Yangi parol 4 xonali raqam bo‘lishi kerak');
    if (oldPin == newPin) throw const AppFailure('Yangi parol eskisidan farq qilishi kerak');
    return _auth.changePassword(oldPin: oldPin, newPin: newPin);
  }
}

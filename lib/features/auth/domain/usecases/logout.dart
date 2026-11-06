import '../repositories/auth_repository.dart';

/// Tizimdan chiqish: server sessiyasi yopiladi, tokenlar o'chiriladi.
/// [beforeLogout] — token hali amal qilayotganda bajariladigan ish (masalan push tokenini o'chirish).
class Logout {
  const Logout(this._auth, [this._beforeLogout]);

  final AuthRepository _auth;
  final Future<void> Function()? _beforeLogout;

  Future<void> call() async {
    try {
      await _beforeLogout?.call();
    } catch (_) {
      // Chiqish baribir davom etadi.
    }
    await _auth.logout();
  }
}

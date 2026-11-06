import '../entities/app_user.dart';
import '../repositories/auth_repository.dart';

/// Saqlangan sessiya bo'yicha joriy foydalanuvchi.
class GetCurrentUser {
  const GetCurrentUser(this._auth);

  final AuthRepository _auth;

  Future<AppUser?> call() => _auth.currentUser();
}

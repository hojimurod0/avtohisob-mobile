import '../entities/app_user.dart';

/// Kirish, chiqish va parol. Server rejimida backend, oflayn rejimda telefondagi PIN.
abstract interface class AuthRepository {
  /// [phone] — "+998XXXXXXXXX", [pin] — 4 xonali raqam.
  Future<AppUser> login({required String phone, required String pin});

  Future<void> logout();

  /// Saqlangan sessiya bo'yicha joriy foydalanuvchi (yo'q bo'lsa null).
  Future<AppUser?> currentUser();

  /// Telefonda saqlangan sessiya bormi (PIN bilan bir marta kirilgan va chiqilmagan).
  bool get hasSession;

  /// Oxirgi kirgan telefon raqami (login maydonini oldindan to'ldirish uchun).
  Future<String?> savedPhone();

  Future<void> savePhone(String phone);

  /// Oxirgi kirgan foydalanuvchi (internetsiz ham — telefondan).
  Future<AppUser?> savedUser();

  Future<void> changePassword({required String oldPin, required String newPin});

  /// Avtosalon nomi o'zgardi (Profilda saqlandi) — keyingi ochilishda ham yangi nom ko'rinsin.
  Future<void> saveDealershipName(String name);

  /// Sessiya tugaganda (refresh token ham eskirgan, xodim bloklangan) signal beradi; qiymat — sabab matni.
  Stream<String?> get sessionExpired;
}

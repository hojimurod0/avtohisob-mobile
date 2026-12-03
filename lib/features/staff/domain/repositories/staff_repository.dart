import '../entities/staff_member.dart';

/// Xodimlar (faqat salon egasi): ro'yxat, qo'shish (cheklovsiz), tahrirlash/bloklash, PIN tiklash, o'chirish.
abstract interface class StaffRepository {
  Future<List<StaffMember>> list();

  /// [phone] — "+998XXXXXXXXX", [pin] — 4 xonali raqam.
  Future<StaffMember> add({required String name, required String phone, required String pin, String position = ''});

  /// Faqat berilgan maydonlar o'zgaradi; `isActive: false` — bloklash.
  Future<StaffMember> update(String id, {String? name, String? position, bool? isActive});

  Future<void> resetPin(String id, String pin);

  /// Xodimni o'chirish; tarixdagi "kim kiritgan" ismi serverda saqlanadi.
  Future<void> remove(String id);
}

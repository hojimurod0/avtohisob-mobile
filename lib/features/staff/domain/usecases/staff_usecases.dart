import '../../../../core/error/app_failure.dart';
import '../../../../core/utils/format.dart';
import '../../../auth/domain/logic/auth_validation.dart';
import '../entities/staff_member.dart';
import '../repositories/staff_repository.dart';

/// Xodim formasi tekshiruvi (sof qoida). To'g'ri bo'lsa null, aks holda birinchi xato matni.
String? validateStaffInput({required String name, String? phone, String? pin}) {
  final n = name.trim();
  if (n.length < 2) return 'Xodim ismini kiriting';
  if (n.length > 60) return 'Ism juda uzun';
  if (phone != null) {
    final error = validateUzPhone(phone);
    if (error != null) return error;
  }
  if (pin != null) {
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) return 'PIN 4 xonali raqam bo‘lishi kerak';
  }
  return null;
}

/// Xodimlar bo'limi amallari (egasi): tekshiradi va repozitoriyga yuboradi.
class ManageStaff {
  const ManageStaff(this._repository);

  final StaffRepository _repository;

  Future<List<StaffMember>> list() => _repository.list();

  Future<StaffMember> add({required String name, required String phone, required String pin, String position = ''}) {
    final error = validateStaffInput(name: name, phone: phone, pin: pin);
    if (error != null) throw AppFailure(error);
    return _repository.add(name: name.trim(), phone: '+998${cleanPhoneDigits(phone)}', pin: pin, position: position.trim());
  }

  Future<StaffMember> edit(StaffMember member, {required String name, required String position}) {
    final error = validateStaffInput(name: name);
    if (error != null) throw AppFailure(error);
    return _repository.update(member.id, name: name.trim(), position: position.trim());
  }

  Future<StaffMember> setActive(StaffMember member, bool active) => _repository.update(member.id, isActive: active);

  Future<void> resetPin(StaffMember member, String pin) {
    final error = validateStaffInput(name: member.name, pin: pin);
    if (error != null) throw AppFailure(error);
    return _repository.resetPin(member.id, pin);
  }

  Future<void> remove(StaffMember member) => _repository.remove(member.id);
}

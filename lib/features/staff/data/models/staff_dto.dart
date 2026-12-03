import '../../../../core/network/json_parsers.dart';
import '../../domain/entities/staff_member.dart';

/// `GET /staff` elementi: `{ id, name, phone, position, is_active, last_login_at, created_at }`.
abstract final class StaffDto {
  static StaffMember fromJson(Map<String, dynamic> json) => StaffMember(
    id: strFrom(json['id']),
    name: strFrom(json['name']),
    phone: strFrom(json['phone']),
    position: strFrom(json['position']),
    isActive: json['is_active'] != false,
    lastLoginAt: dateOrNull(json['last_login_at']),
    createdAt: dateOrNull(json['created_at']),
  );
}

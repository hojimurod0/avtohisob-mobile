import 'package:equatable/equatable.dart';

/// Salon xodimi (egasi qo'shadi): telefon + PIN bilan kiradi, lavozim — faqat matn.
class StaffMember extends Equatable {
  const StaffMember({
    required this.id,
    required this.name,
    required this.phone,
    this.position = '',
    this.isActive = true,
    this.lastLoginAt,
    this.createdAt,
  });

  /// Server identifikatori (satr ko'rinishida).
  final String id;
  final String name;
  final String phone;
  final String position;

  /// false — bloklangan: kira olmaydi, ochiq sessiyalari yopilgan.
  final bool isActive;
  final DateTime? lastLoginAt;
  final DateTime? createdAt;

  @override
  List<Object?> get props => [id, name, phone, position, isActive, lastLoginAt, createdAt];
}

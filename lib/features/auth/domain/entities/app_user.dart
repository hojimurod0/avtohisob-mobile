import 'package:equatable/equatable.dart';

/// `owner` — salon egasi (hammasi), `staff` — xodim (umumiy hisobot/foyda, bekor qilish yo'q; mashina tannarxi/foydasi bor).
enum UserRole {
  owner,
  staff;

  /// Server qiymati: `owner` | `staff` (eski `manager` ham xodim).
  static UserRole parse(String? value) => switch (value?.trim().toLowerCase()) {
    'staff' || 'manager' => UserRole.staff,
    _ => UserRole.owner,
  };
}

/// Tizimga kirgan foydalanuvchi (salon egasi yoki xodim).
class AppUser extends Equatable {
  const AppUser({
    required this.id,
    required this.name,
    required this.phone,
    this.role = UserRole.owner,
    this.position = '',
    this.dealershipId,
    this.dealershipName = '',
  });

  final int id;
  final String name;
  final String phone;
  final UserRole role;

  /// Xodim lavozimi (faqat matn, masalan "Menejer").
  final String position;
  final int? dealershipId;
  final String dealershipName;

  /// Faqat egasi: umumiy hisobot/foyda, umumiy xarajatlar, bekor qilish, o'chirish, sozlamalar, xodimlar (v3: mashina tannarxi/foydasi — hammaga).
  bool get isOwner => role == UserRole.owner;

  AppUser copyWith({String? dealershipName}) => AppUser(
    id: id,
    name: name,
    phone: phone,
    role: role,
    position: position,
    dealershipId: dealershipId,
    dealershipName: dealershipName ?? this.dealershipName,
  );

  @override
  List<Object?> get props => [id, name, phone, role, position, dealershipId, dealershipName];
}

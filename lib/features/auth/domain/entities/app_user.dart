import 'package:equatable/equatable.dart';

enum UserRole { owner, manager }

/// Tizimga kirgan foydalanuvchi (diler egasi yoki menejer).
class AppUser extends Equatable {
  const AppUser({
    required this.id,
    required this.name,
    required this.phone,
    this.role = UserRole.owner,
    this.dealershipId,
    this.dealershipName = '',
  });

  final int id;
  final String name;
  final String phone;
  final UserRole role;
  final int? dealershipId;
  final String dealershipName;

  /// Faqat egasi: sotuvni/to'lovni bekor qilish, mashina o'chirish.
  bool get isOwner => role == UserRole.owner;

  AppUser copyWith({String? dealershipName}) => AppUser(
    id: id,
    name: name,
    phone: phone,
    role: role,
    dealershipId: dealershipId,
    dealershipName: dealershipName ?? this.dealershipName,
  );

  @override
  List<Object?> get props => [id, name, phone, role, dealershipId, dealershipName];
}

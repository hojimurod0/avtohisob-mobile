import 'package:json_annotation/json_annotation.dart';

import '../../domain/entities/app_user.dart';
import '../../../../core/network/json_parsers.dart';

part 'auth_dto.g.dart';

/// `POST /auth/login`, `/auth/register` va `GET /auth/me` javobi.
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class AuthUserDto {
  const AuthUserDto({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.dealershipId,
    required this.dealershipName,
    this.position = '',
    this.ownerName = '',
    this.token,
    this.accessToken,
    this.refreshToken,
    this.expiresIn,
  });

  @JsonKey(fromJson: intFrom)
  final int id;
  @JsonKey(fromJson: strFrom)
  final String name;
  @JsonKey(fromJson: strFrom)
  final String phone;
  @JsonKey(fromJson: strFrom)
  final String role;
  @JsonKey(fromJson: intOrNull)
  final int? dealershipId;
  @JsonKey(fromJson: strFrom)
  final String dealershipName;
  @JsonKey(fromJson: strFrom)
  final String position;
  @JsonKey(fromJson: strFrom)
  final String ownerName;
  final String? token;
  final String? accessToken;
  final String? refreshToken;
  @JsonKey(fromJson: intOrNull)
  final int? expiresIn;

  factory AuthUserDto.fromJson(Map<String, dynamic> json) => _$AuthUserDtoFromJson(json);

  /// Server ikkala nom bilan ham yuboradi: `access_token` ustun.
  String? get effectiveAccessToken => (accessToken?.isNotEmpty ?? false) ? accessToken : token;

  AppUser toEntity() => AppUser(
    id: id,
    name: name,
    phone: phone,
    role: UserRole.parse(role),
    position: position,
    dealershipId: dealershipId,
    dealershipName: dealershipName,
  );
}

@JsonSerializable(fieldRename: FieldRename.snake, createFactory: false)
class LoginRequestDto {
  const LoginRequestDto({required this.phone, required this.password});

  final String phone;
  final String password;

  Map<String, dynamic> toJson() => _$LoginRequestDtoToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake, createFactory: false)
class ChangePasswordRequestDto {
  const ChangePasswordRequestDto({required this.oldPassword, required this.newPassword});

  final String oldPassword;
  final String newPassword;

  Map<String, dynamic> toJson() => _$ChangePasswordRequestDtoToJson(this);
}

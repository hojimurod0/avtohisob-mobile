// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AuthUserDto _$AuthUserDtoFromJson(Map<String, dynamic> json) => AuthUserDto(
  id: intFrom(json['id']),
  name: strFrom(json['name']),
  phone: strFrom(json['phone']),
  role: strFrom(json['role']),
  dealershipId: intOrNull(json['dealership_id']),
  dealershipName: strFrom(json['dealership_name']),
  position: json['position'] == null ? '' : strFrom(json['position']),
  ownerName: json['owner_name'] == null ? '' : strFrom(json['owner_name']),
  token: json['token'] as String?,
  accessToken: json['access_token'] as String?,
  refreshToken: json['refresh_token'] as String?,
  expiresIn: intOrNull(json['expires_in']),
);

Map<String, dynamic> _$LoginRequestDtoToJson(LoginRequestDto instance) =>
    <String, dynamic>{'phone': instance.phone, 'password': instance.password};

Map<String, dynamic> _$ChangePasswordRequestDtoToJson(
  ChangePasswordRequestDto instance,
) => <String, dynamic>{
  'old_password': instance.oldPassword,
  'new_password': instance.newPassword,
};

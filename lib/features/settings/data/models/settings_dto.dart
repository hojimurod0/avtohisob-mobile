import 'package:json_annotation/json_annotation.dart';

import '../../domain/entities/dealer_settings.dart';
import '../../../../core/network/json_parsers.dart';

part 'settings_dto.g.dart';

/// `GET /settings` javobi va `PUT /settings` so'rovi.
@JsonSerializable(fieldRename: FieldRename.snake, includeIfNull: false)
class SettingsDto {
  const SettingsDto({this.dealershipName, this.accountantPhone, this.accountantTelegramChatId, this.reminderEnabled, this.reminderTime});

  factory SettingsDto.fromEntity(DealerSettings s) => SettingsDto(
    dealershipName: s.dealershipName.isEmpty ? null : s.dealershipName,
    accountantPhone: apiPhone(s.accountantPhone),
    reminderEnabled: s.reminderEnabled,
    reminderTime: s.reminderTime,
  );

  final String? dealershipName;
  final String? accountantPhone;
  final String? accountantTelegramChatId;
  final bool? reminderEnabled;
  final String? reminderTime;

  factory SettingsDto.fromJson(Map<String, dynamic> json) => _$SettingsDtoFromJson(json);

  Map<String, dynamic> toJson() => _$SettingsDtoToJson(this);

  DealerSettings toEntity() => DealerSettings(
    dealershipName: dealershipName ?? '',
    accountantPhone: accountantPhone ?? '',
    reminderEnabled: reminderEnabled ?? true,
    reminderTime: reminderTime ?? '09:00',
  );
}

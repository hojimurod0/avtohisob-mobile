// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SettingsDto _$SettingsDtoFromJson(Map<String, dynamic> json) => SettingsDto(
  dealershipName: json['dealership_name'] as String?,
  accountantPhone: json['accountant_phone'] as String?,
  accountantTelegramChatId: json['accountant_telegram_chat_id'] as String?,
  reminderEnabled: json['reminder_enabled'] as bool?,
  reminderTime: json['reminder_time'] as String?,
);

Map<String, dynamic> _$SettingsDtoToJson(SettingsDto instance) =>
    <String, dynamic>{
      'dealership_name': ?instance.dealershipName,
      'accountant_phone': ?instance.accountantPhone,
      'accountant_telegram_chat_id': ?instance.accountantTelegramChatId,
      'reminder_enabled': ?instance.reminderEnabled,
      'reminder_time': ?instance.reminderTime,
    };

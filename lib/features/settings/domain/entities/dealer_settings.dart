import 'package:equatable/equatable.dart';

/// Dilerlik sozlamalari (serverda saqlanadi).
class DealerSettings extends Equatable {
  const DealerSettings({this.dealershipName = '', this.accountantPhone = '', this.reminderEnabled = true, this.reminderTime = '09:00'});

  final String dealershipName;
  final String accountantPhone;
  final bool reminderEnabled;

  /// "HH:mm", Toshkent vaqti.
  final String reminderTime;

  DealerSettings copyWith({String? dealershipName, String? accountantPhone, bool? reminderEnabled, String? reminderTime}) => DealerSettings(
    dealershipName: dealershipName ?? this.dealershipName,
    accountantPhone: accountantPhone ?? this.accountantPhone,
    reminderEnabled: reminderEnabled ?? this.reminderEnabled,
    reminderTime: reminderTime ?? this.reminderTime,
  );

  @override
  List<Object?> get props => [dealershipName, accountantPhone, reminderEnabled, reminderTime];
}

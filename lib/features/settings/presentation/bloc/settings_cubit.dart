import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/domain/usecases/change_password.dart';
import '../../../auth/domain/usecases/get_saved_phone.dart';
import '../../domain/entities/dealer_settings.dart';
import '../../domain/usecases/get_settings.dart';
import '../../domain/usecases/update_settings.dart';

class SettingsState extends Equatable {
  const SettingsState({this.settings, this.savedPhone, this.loading = false});

  final DealerSettings? settings;
  final String? savedPhone;
  final bool loading;

  SettingsState copyWith({DealerSettings? settings, String? savedPhone, bool? loading}) => SettingsState(
    settings: settings ?? this.settings,
    savedPhone: savedPhone ?? this.savedPhone,
    loading: loading ?? this.loading,
  );

  @override
  List<Object?> get props => [settings, savedPhone, loading];
}

class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit({
    required GetSettings getSettings,
    required UpdateSettings updateSettings,
    required ChangePassword changePassword,
    GetSavedPhone? getSavedPhone,
    this.loadRemote = true,
  }) : _getSettings = getSettings,
       _updateSettings = updateSettings,
       _changePassword = changePassword,
       _getSavedPhone = getSavedPhone,
       super(const SettingsState());

  final GetSettings _getSettings;
  final UpdateSettings _updateSettings;
  final ChangePassword _changePassword;
  final GetSavedPhone? _getSavedPhone;

  /// Xodimda false: salon sozlamalari faqat egasiga (`403 FORBIDDEN_FOR_STAFF`), nom `/auth/me` dan keladi.
  final bool loadRemote;

  Future<void> load() async {
    emit(state.copyWith(loading: true));
    final phone = await _getSavedPhone?.call();
    DealerSettings? loaded = state.settings;
    try {
      if (loadRemote) loaded = await _getSettings();
    } catch (_) {
      // Internet bo'lmasa — telefondagi nom ko'rinadi, tahrirlashda qayta yuklanadi.
    }
    if (!isClosed) emit(state.copyWith(settings: loaded, savedPhone: phone, loading: false));
  }

  Future<DealerSettings> updateDealer({
    DealerSettings? initial,
    required String dealershipName,
    required String accountantPhone,
  }) async {
    final base = initial ?? state.settings ?? await _getSettings();
    final saved = await _updateSettings(
      base.copyWith(dealershipName: dealershipName, accountantPhone: accountantPhone),
    );
    if (!isClosed) emit(state.copyWith(settings: saved));
    return saved;
  }

  Future<void> changePassword({required String oldPin, required String newPin}) =>
      _changePassword(oldPin: oldPin, newPin: newPin);
}


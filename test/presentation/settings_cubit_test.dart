import 'package:avtohisob/features/auth/domain/usecases/change_password.dart';
import 'package:avtohisob/features/auth/domain/usecases/get_saved_phone.dart';
import 'package:avtohisob/features/settings/domain/entities/dealer_settings.dart';
import 'package:avtohisob/features/settings/domain/repositories/settings_repository.dart';
import 'package:avtohisob/features/settings/domain/usecases/get_settings.dart';
import 'package:avtohisob/features/settings/domain/usecases/update_settings.dart';
import 'package:avtohisob/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_bloc_test.dart';

class _FakeSettingsRepo implements SettingsRepository {
  DealerSettings current = const DealerSettings(dealershipName: 'Avto Lux', accountantPhone: '+998 90 111 22 33');

  @override
  Future<DealerSettings> getSettings() async => current;

  @override
  Future<DealerSettings> updateSettings(DealerSettings settings) async => current = settings;
}

void main() {
  test('SettingsCubit loads, updates dealership, and delegates password change', () async {
    final settingsRepo = _FakeSettingsRepo();
    final authRepo = FakeAuthRepository()..lastPhone = '+998940090356';
    final cubit = SettingsCubit(
      getSettings: GetSettings(settingsRepo),
      updateSettings: UpdateSettings(settingsRepo),
      changePassword: ChangePassword(authRepo),
      getSavedPhone: GetSavedPhone(authRepo),
    );

    await cubit.load();
    expect(cubit.state.settings?.dealershipName, 'Avto Lux');
    expect(cubit.state.savedPhone, '+998940090356');

    final updated = await cubit.updateDealer(dealershipName: 'AvtoHisob', accountantPhone: '+998 90 999 88 77');
    expect(updated.dealershipName, 'AvtoHisob');
    expect(cubit.state.settings?.dealershipName, 'AvtoHisob');

    await cubit.changePassword(oldPin: '7777', newPin: '1234');
    await cubit.close();
  });
}


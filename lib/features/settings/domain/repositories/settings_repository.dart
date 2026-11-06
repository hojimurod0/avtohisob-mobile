import '../entities/dealer_settings.dart';

abstract interface class SettingsRepository {
  Future<DealerSettings> getSettings();

  Future<DealerSettings> updateSettings(DealerSettings settings);
}

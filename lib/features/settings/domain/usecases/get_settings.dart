import '../entities/dealer_settings.dart';
import '../repositories/settings_repository.dart';

class GetSettings {
  const GetSettings(this._settings);

  final SettingsRepository _settings;

  Future<DealerSettings> call() => _settings.getSettings();
}

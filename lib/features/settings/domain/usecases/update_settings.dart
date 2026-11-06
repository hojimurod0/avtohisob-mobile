import '../entities/dealer_settings.dart';
import '../repositories/settings_repository.dart';

class UpdateSettings {
  const UpdateSettings(this._settings);

  final SettingsRepository _settings;

  Future<DealerSettings> call(DealerSettings settings) => _settings.updateSettings(settings);
}

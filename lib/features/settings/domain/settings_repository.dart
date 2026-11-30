import '../models/app_settings.dart';

/// Abstraction for persisting and loading user preferences.
abstract interface class SettingsRepository {
  Future<AppSettings> loadSettings();
  Future<void> saveSettings(AppSettings settings);
}

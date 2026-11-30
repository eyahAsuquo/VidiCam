import 'package:flutter/foundation.dart';
import 'package:vidicam/features/camera/models/camera_quality.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import '../domain/settings_repository.dart';
import '../models/app_settings.dart';

/// Thin ChangeNotifier controller managing user recording preferences.
class SettingsController extends ChangeNotifier {
  final SettingsRepository _repository;

  AppSettings _currentSettings = const AppSettings();

  SettingsController(this._repository);

  AppSettings get settings => _currentSettings;

  Future<AppSettings> loadSettings() async {
    _currentSettings = await _repository.loadSettings();
    notifyListeners();
    return _currentSettings;
  }

  Future<void> updateSettings(AppSettings newSettings) async {
    _currentSettings = newSettings;
    notifyListeners();
    await _repository.saveSettings(newSettings);
  }

  Future<void> updateMode(RecordingMode mode) =>
      updateSettings(_currentSettings.copyWith(defaultMode: mode));

  Future<void> updateQuality(CameraQuality quality) =>
      updateSettings(_currentSettings.copyWith(defaultQuality: quality));

  Future<void> toggleAudio([bool? enabled]) => updateSettings(
        _currentSettings.copyWith(
          audioEnabled: enabled ?? !_currentSettings.audioEnabled,
        ),
      );

  Future<void> updateDualLayout(DualCameraLayout layout) =>
      updateSettings(_currentSettings.copyWith(defaultDualLayout: layout));
}

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/app_settings.dart';
import '../../models/camera_quality.dart';
import '../../models/recording_mode.dart';
import '../../models/dual_camera_layout.dart';

class SettingsService extends ChangeNotifier {
  static const _keyMode = 'vidicam_pref_mode';
  static const _keyQuality = 'vidicam_pref_quality';
  static const _keyAudio = 'vidicam_pref_audio';
  static const _keyCamera = 'vidicam_pref_camera';
  static const _keyDualLayout = 'vidicam_pref_dual_layout';

  AppSettings _currentSettings = const AppSettings();
  AppSettings get settings => _currentSettings;

  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    final modeStr = prefs.getString(_keyMode);
    final qualityStr = prefs.getString(_keyQuality);
    final audio = prefs.getBool(_keyAudio) ?? true;
    final cameraStr = prefs.getString(_keyCamera);
    final dualLayoutStr = prefs.getString(_keyDualLayout);

    _currentSettings = AppSettings(
      defaultMode: modeStr == 'dual' ? RecordingMode.dual : RecordingMode.single,
      defaultQuality: CameraQualityExt.fromString(qualityStr),
      audioEnabled: audio,
      defaultCamera: cameraStr == 'front'
          ? PrimaryCameraSource.front
          : PrimaryCameraSource.back,
      defaultDualLayout: dualLayoutStr == 'split'
          ? DualCameraLayout.split
          : DualCameraLayout.pip,
    );

    notifyListeners();
    return _currentSettings;
  }

  Future<void> updateSettings(AppSettings newSettings) async {
    _currentSettings = newSettings;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyMode, newSettings.defaultMode.name);
    await prefs.setString(_keyQuality, newSettings.defaultQuality.shortName);
    await prefs.setBool(_keyAudio, newSettings.audioEnabled);
    await prefs.setString(_keyCamera, newSettings.defaultCamera.name);
    await prefs.setString(_keyDualLayout, newSettings.defaultDualLayout.name);
  }

  Future<void> updateMode(RecordingMode mode) async {
    await updateSettings(_currentSettings.copyWith(defaultMode: mode));
  }

  Future<void> updateQuality(CameraQuality quality) async {
    await updateSettings(_currentSettings.copyWith(defaultQuality: quality));
  }

  Future<void> toggleAudio([bool? enabled]) async {
    await updateSettings(
      _currentSettings.copyWith(
        audioEnabled: enabled ?? !_currentSettings.audioEnabled,
      ),
    );
  }

  Future<void> updateDualLayout(DualCameraLayout layout) async {
    await updateSettings(_currentSettings.copyWith(defaultDualLayout: layout));
  }
}

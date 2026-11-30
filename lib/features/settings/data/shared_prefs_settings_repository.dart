import 'package:shared_preferences/shared_preferences.dart';
import 'package:vidicam/core/constants/app_strings.dart';
import 'package:vidicam/features/camera/models/camera_quality.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import '../domain/settings_repository.dart';
import '../models/app_settings.dart';

/// SharedPreferences-backed implementation of [SettingsRepository].
class SharedPrefsSettingsRepository implements SettingsRepository {
  @override
  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    final modeStr = prefs.getString(AppStrings.prefKeyMode);
    final qualityStr = prefs.getString(AppStrings.prefKeyQuality);
    final audio = prefs.getBool(AppStrings.prefKeyAudio) ?? true;
    final cameraStr = prefs.getString(AppStrings.prefKeyCamera);
    final dualLayoutStr = prefs.getString(AppStrings.prefKeyDualLayout);

    return AppSettings(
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
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppStrings.prefKeyMode, settings.defaultMode.name);
    await prefs.setString(
        AppStrings.prefKeyQuality, settings.defaultQuality.shortName);
    await prefs.setBool(AppStrings.prefKeyAudio, settings.audioEnabled);
    await prefs.setString(
        AppStrings.prefKeyCamera, settings.defaultCamera.name);
    await prefs.setString(
        AppStrings.prefKeyDualLayout, settings.defaultDualLayout.name);
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vidicam/features/camera/models/camera_quality.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import 'package:vidicam/features/settings/controllers/settings_controller.dart';
import 'package:vidicam/features/settings/data/shared_prefs_settings_repository.dart';

void main() {
  group('SettingsController Tests', () {
    test('Default quality is 720p HD at 30 fps target', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = SettingsController(SharedPrefsSettingsRepository());
      final settings = await controller.loadSettings();

      expect(settings.defaultQuality, CameraQuality.p720);
      expect(settings.defaultMode, RecordingMode.single);
      expect(settings.audioEnabled, isTrue);
      expect(settings.defaultDualLayout, DualCameraLayout.pip);
    });

    test('Persists and loads updated user preferences', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = SettingsController(SharedPrefsSettingsRepository());
      await controller.loadSettings();

      final updated = controller.settings.copyWith(
        defaultQuality: CameraQuality.p1080,
        defaultMode: RecordingMode.dual,
        defaultDualLayout: DualCameraLayout.split,
        audioEnabled: false,
      );

      await controller.updateSettings(updated);

      expect(controller.settings.defaultQuality, CameraQuality.p1080);
      expect(controller.settings.defaultMode, RecordingMode.dual);
      expect(controller.settings.defaultDualLayout, DualCameraLayout.split);
      expect(controller.settings.audioEnabled, isFalse);

      final reloadedController =
          SettingsController(SharedPrefsSettingsRepository());
      final reloaded = await reloadedController.loadSettings();
      expect(reloaded.defaultQuality, CameraQuality.p1080);
      expect(reloaded.defaultMode, RecordingMode.dual);
    });
  });
}

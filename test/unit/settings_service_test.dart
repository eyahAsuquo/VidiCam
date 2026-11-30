import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vidicam/models/camera_quality.dart';
import 'package:vidicam/models/dual_camera_layout.dart';
import 'package:vidicam/models/recording_mode.dart';
import 'package:vidicam/services/settings/settings_service.dart';

void main() {
  group('SettingsService Tests', () {
    test('Default quality is 720p HD at 30 fps target', () async {
      SharedPreferences.setMockInitialValues({});
      final service = SettingsService();
      final settings = await service.loadSettings();

      expect(settings.defaultQuality, CameraQuality.p720);
      expect(settings.defaultMode, RecordingMode.single);
      expect(settings.audioEnabled, isTrue);
      expect(settings.defaultDualLayout, DualCameraLayout.pip);
    });

    test('Persists and loads updated user preferences', () async {
      SharedPreferences.setMockInitialValues({});
      final service = SettingsService();
      await service.loadSettings();

      final updated = service.settings.copyWith(
        defaultQuality: CameraQuality.p1080,
        defaultMode: RecordingMode.dual,
        defaultDualLayout: DualCameraLayout.split,
        audioEnabled: false,
      );

      await service.updateSettings(updated);

      // Verify in-memory and reloaded persistence
      expect(service.settings.defaultQuality, CameraQuality.p1080);
      expect(service.settings.defaultMode, RecordingMode.dual);
      expect(service.settings.defaultDualLayout, DualCameraLayout.split);
      expect(service.settings.audioEnabled, isFalse);

      final reloadedService = SettingsService();
      final reloaded = await reloadedService.loadSettings();
      expect(reloaded.defaultQuality, CameraQuality.p1080);
      expect(reloaded.defaultMode, RecordingMode.dual);
    });
  });
}

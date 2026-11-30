import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vidicam/features/camera/controllers/camera_controller.dart';
import 'package:vidicam/features/camera/data/permission_service.dart';
import 'package:vidicam/features/camera/models/camera_quality.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import 'package:vidicam/features/review/controllers/video_playback_controller.dart';
import 'package:vidicam/features/review/data/gal_gallery_export_repository.dart';
import 'package:vidicam/features/settings/controllers/settings_controller.dart';
import 'package:vidicam/features/settings/data/shared_prefs_settings_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Provider State Management Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('com.vidicam/dual_camera'),
        (MethodCall call) async {
          if (call.method == 'setLayout' || call.method == 'disposeDualCamera') {
            return true;
          }
          if (call.method == 'checkDualCameraCapability') {
            return {
              'isSupported': true,
              'deviceModel': 'Test Device',
              'osVersion': '14.0',
              'maxSupportedQuality': '720p',
              'reason': null,
              'supportedCombinations': [
                {'primary': 'back', 'secondary': 'front'}
              ],
            };
          }
          return null;
        },
      );
    });

    test('SettingsController notifies listeners on loadSettings and updateSettings', () async {
      final settingsController =
          SettingsController(SharedPrefsSettingsRepository());
      int notifyCount = 0;
      settingsController.addListener(() {
        notifyCount++;
      });

      await settingsController.loadSettings();
      expect(notifyCount, 1);

      await settingsController.updateMode(RecordingMode.dual);
      expect(notifyCount, 2);
      expect(settingsController.settings.defaultMode, RecordingMode.dual);

      await settingsController.updateQuality(CameraQuality.p1080);
      expect(notifyCount, 3);
      expect(settingsController.settings.defaultQuality, CameraQuality.p1080);

      await settingsController.toggleAudio(false);
      expect(notifyCount, 4);
      expect(settingsController.settings.audioEnabled, isFalse);

      await settingsController.updateDualLayout(DualCameraLayout.split);
      expect(notifyCount, 5);
      expect(
          settingsController.settings.defaultDualLayout, DualCameraLayout.split);
    });

    test('CameraController coordinates mode, layout, and simulation', () async {
      final cameraController =
          CameraController(permissionRepository: PermissionService());
      int notifyCount = 0;
      cameraController.addListener(() {
        notifyCount++;
      });

      expect(cameraController.mode, RecordingMode.single);
      expect(cameraController.dualLayout, DualCameraLayout.pip);
      expect(cameraController.isRecording, isFalse);

      await cameraController.setDualLayout(DualCameraLayout.split);
      expect(cameraController.dualLayout, DualCameraLayout.split);
      expect(notifyCount, greaterThanOrEqualTo(1));

      cameraController.enableSimulationMode();
      expect(cameraController.singleCameraService.isSimulated, isTrue);

      cameraController.dispose();
    });

    test('CameraController switches mode back and forth without post-disposal assertions', () async {
      final cameraController =
          CameraController(permissionRepository: PermissionService());
      expect(cameraController.mode, RecordingMode.single);

      await cameraController.switchMode(RecordingMode.dual);
      expect(cameraController.mode, RecordingMode.dual);

      await cameraController.switchMode(RecordingMode.single);
      expect(cameraController.mode, RecordingMode.single);

      cameraController.enableSimulationMode();
      expect(cameraController.singleCameraService.isSimulated, isTrue);

      cameraController.dispose();
    });

    test('VideoPlaybackController handles missing file and initial playback state gracefully', () async {
      final playbackController =
          VideoPlaybackController(GalGalleryExportRepository());
      int notifyCount = 0;
      playbackController.addListener(() {
        notifyCount++;
      });

      expect(playbackController.isInitialized, isFalse);
      expect(playbackController.isPlaying, isFalse);
      expect(playbackController.isExporting, isFalse);

      await playbackController.initialize('nonexistent_path/video.mp4');

      expect(playbackController.isInitialized, isFalse);
      expect(playbackController.errorMessage, isNotNull);
      expect(notifyCount, greaterThan(0));

      playbackController.dispose();
    });
  });
}

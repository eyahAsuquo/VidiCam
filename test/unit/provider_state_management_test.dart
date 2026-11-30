import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vidicam/models/camera_quality.dart';
import 'package:vidicam/models/dual_camera_layout.dart';
import 'package:vidicam/models/recording_mode.dart';
import 'package:vidicam/providers/camera_provider.dart';
import 'package:vidicam/providers/video_playback_provider.dart';
import 'package:vidicam/services/settings/settings_service.dart';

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

    test('SettingsService notifies listeners on loadSettings and updateSettings', () async {
      final settingsService = SettingsService();
      int notifyCount = 0;
      settingsService.addListener(() {
        notifyCount++;
      });

      // 1. Initial load
      await settingsService.loadSettings();
      expect(notifyCount, 1);

      // 2. Update mode
      await settingsService.updateMode(RecordingMode.dual);
      expect(notifyCount, 2);
      expect(settingsService.settings.defaultMode, RecordingMode.dual);

      // 3. Update quality
      await settingsService.updateQuality(CameraQuality.p1080);
      expect(notifyCount, 3);
      expect(settingsService.settings.defaultQuality, CameraQuality.p1080);

      // 4. Toggle audio
      await settingsService.toggleAudio(false);
      expect(notifyCount, 4);
      expect(settingsService.settings.audioEnabled, isFalse);

      // 5. Update dual layout
      await settingsService.updateDualLayout(DualCameraLayout.split);
      expect(notifyCount, 5);
      expect(settingsService.settings.defaultDualLayout, DualCameraLayout.split);
    });

    test('CameraProvider coordinates mode, layout, and simulation', () {
      final cameraProvider = CameraProvider();
      int notifyCount = 0;
      cameraProvider.addListener(() {
        notifyCount++;
      });

      expect(cameraProvider.mode, RecordingMode.single);
      expect(cameraProvider.dualLayout, DualCameraLayout.pip);
      expect(cameraProvider.isRecording, isFalse);

      // Change layout
      cameraProvider.setDualLayout(DualCameraLayout.split);
      expect(cameraProvider.dualLayout, DualCameraLayout.split);
      expect(notifyCount, greaterThanOrEqualTo(1));

      // Enable simulation mode
      cameraProvider.enableSimulationMode();
      expect(cameraProvider.singleCameraService.isSimulated, isTrue);

      cameraProvider.dispose();
    });

    test('CameraProvider switches mode back and forth without post-disposal assertions', () async {
      final cameraProvider = CameraProvider();
      expect(cameraProvider.mode, RecordingMode.single);

      // Switch to Dual
      await cameraProvider.switchMode(RecordingMode.dual);
      expect(cameraProvider.mode, RecordingMode.dual);

      // Switch back to Single
      await cameraProvider.switchMode(RecordingMode.single);
      expect(cameraProvider.mode, RecordingMode.single);

      // Verify singleCameraService is still fully functional and listeners can be notified
      cameraProvider.enableSimulationMode();
      expect(cameraProvider.singleCameraService.isSimulated, isTrue);

      cameraProvider.dispose();
    });

    test('VideoPlaybackProvider handles missing file and initial playback state gracefully', () async {
      final playbackProvider = VideoPlaybackProvider();
      int notifyCount = 0;
      playbackProvider.addListener(() {
        notifyCount++;
      });

      expect(playbackProvider.isInitialized, isFalse);
      expect(playbackProvider.isPlaying, isFalse);
      expect(playbackProvider.isExporting, isFalse);

      // Attempt to load nonexistent file
      await playbackProvider.initialize('nonexistent_path/video.mp4');

      expect(playbackProvider.isInitialized, isFalse);
      expect(playbackProvider.errorMessage, isNotNull);
      expect(notifyCount, greaterThan(0));

      playbackProvider.dispose();
    });
  });
}

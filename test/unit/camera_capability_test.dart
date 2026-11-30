import 'package:flutter_test/flutter_test.dart';
import 'package:vidicam/features/camera/models/camera_capability.dart';
import 'package:vidicam/features/camera/models/camera_quality.dart';

void main() {
  group('CameraCapability Model Tests', () {
    test('Constructs supported capability from native platform map', () {
      final nativeMap = {
        'isSupported': true,
        'frontCameraId': '1',
        'backCameraId': '0',
        'maxSupportedQuality': '720p',
        'deviceModel': 'Google Pixel 8 Pro',
        'osVersion': 'Android 14',
        'reason': 'Concurrent front and rear camera recording is fully supported.',
        'supportedCombinations': ['0 + 1'],
      };

      final cap = CameraCapability.fromMap(nativeMap);
      expect(cap.isDualCameraSupported, isTrue);
      expect(cap.frontCameraId, '1');
      expect(cap.backCameraId, '0');
      expect(cap.maxQuality, CameraQuality.p720);
      expect(cap.deviceModel, 'Google Pixel 8 Pro');
      expect(cap.supportedCombinations.length, 1);
    });

    test('Constructs unsupported capability with explicit reason', () {
      final unsupported = CameraCapability.unsupported(
        reason: 'Device hardware HAL does not support concurrent camera streams.',
        deviceModel: 'Samsung Galaxy A12',
        osVersion: 'Android 12',
      );

      expect(unsupported.isDualCameraSupported, isFalse);
      expect(unsupported.reason, contains('does not support'));
      expect(unsupported.deviceModel, 'Samsung Galaxy A12');
    });

    test('Quality parser handles 720p default correctly', () {
      expect(CameraQualityExt.fromString('720p'), CameraQuality.p720);
      expect(CameraQualityExt.fromString('1080p'), CameraQuality.p1080);
      expect(CameraQualityExt.fromString('480p'), CameraQuality.p480);
      expect(CameraQualityExt.fromString('unknown'), CameraQuality.p720); // fallback default
    });
  });
}

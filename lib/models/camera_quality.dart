import 'package:camera/camera.dart';

enum CameraQuality {
  p480,
  p720,
  p1080,
}

extension CameraQualityExt on CameraQuality {
  String get displayName {
    switch (this) {
      case CameraQuality.p480:
        return '480p (SD)';
      case CameraQuality.p720:
        return '720p HD (Default 30 fps)';
      case CameraQuality.p1080:
        return '1080p Full HD';
    }
  }

  String get shortName {
    switch (this) {
      case CameraQuality.p480:
        return '480p';
      case CameraQuality.p720:
        return '720p';
      case CameraQuality.p1080:
        return '1080p';
    }
  }

  int get width {
    switch (this) {
      case CameraQuality.p480:
        return 720;
      case CameraQuality.p720:
        return 1280;
      case CameraQuality.p1080:
        return 1920;
    }
  }

  int get height {
    switch (this) {
      case CameraQuality.p480:
        return 480;
      case CameraQuality.p720:
        return 720;
      case CameraQuality.p1080:
        return 1080;
    }
  }

  ResolutionPreset toResolutionPreset() {
    switch (this) {
      case CameraQuality.p480:
        return ResolutionPreset.medium;
      case CameraQuality.p720:
        return ResolutionPreset.high; // 720p in Flutter camera plugin
      case CameraQuality.p1080:
        return ResolutionPreset.veryHigh; // 1080p
    }
  }

  static CameraQuality fromString(String? value) {
    switch (value) {
      case '480p':
      case 'p480':
        return CameraQuality.p480;
      case '1080p':
      case 'p1080':
        return CameraQuality.p1080;
      case '720p':
      case 'p720':
      default:
        return CameraQuality.p720;
    }
  }
}

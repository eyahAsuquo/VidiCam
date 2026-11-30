import 'package:vidicam/features/camera/models/camera_quality.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';

class AppSettings {
  final RecordingMode defaultMode;
  final CameraQuality defaultQuality;
  final bool audioEnabled;
  final PrimaryCameraSource defaultCamera;
  final DualCameraLayout defaultDualLayout;

  const AppSettings({
    this.defaultMode = RecordingMode.single,
    this.defaultQuality = CameraQuality.p720,
    this.audioEnabled = true,
    this.defaultCamera = PrimaryCameraSource.back,
    this.defaultDualLayout = DualCameraLayout.pip,
  });

  AppSettings copyWith({
    RecordingMode? defaultMode,
    CameraQuality? defaultQuality,
    bool? audioEnabled,
    PrimaryCameraSource? defaultCamera,
    DualCameraLayout? defaultDualLayout,
  }) {
    return AppSettings(
      defaultMode: defaultMode ?? this.defaultMode,
      defaultQuality: defaultQuality ?? this.defaultQuality,
      audioEnabled: audioEnabled ?? this.audioEnabled,
      defaultCamera: defaultCamera ?? this.defaultCamera,
      defaultDualLayout: defaultDualLayout ?? this.defaultDualLayout,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'defaultMode': defaultMode.name,
      'defaultQuality': defaultQuality.shortName,
      'audioEnabled': audioEnabled,
      'defaultCamera': defaultCamera.name,
      'defaultDualLayout': defaultDualLayout.name,
    };
  }

  factory AppSettings.fromMap(Map<String, dynamic> map) {
    return AppSettings(
      defaultMode: (map['defaultMode'] as String?) == 'dual'
          ? RecordingMode.dual
          : RecordingMode.single,
      defaultQuality: CameraQualityExt.fromString(map['defaultQuality'] as String?),
      audioEnabled: map['audioEnabled'] as bool? ?? true,
      defaultCamera: (map['defaultCamera'] as String?) == 'front'
          ? PrimaryCameraSource.front
          : PrimaryCameraSource.back,
      defaultDualLayout: (map['defaultDualLayout'] as String?) == 'split'
          ? DualCameraLayout.split
          : DualCameraLayout.pip,
    );
  }
}

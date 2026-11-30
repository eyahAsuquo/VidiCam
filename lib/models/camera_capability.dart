import 'camera_quality.dart';

class CameraCapability {
  final bool isDualCameraSupported;
  final String? frontCameraId;
  final String? backCameraId;
  final CameraQuality maxQuality;
  final String deviceModel;
  final String osVersion;
  final String reason;
  final List<String> supportedCombinations;

  const CameraCapability({
    required this.isDualCameraSupported,
    this.frontCameraId,
    this.backCameraId,
    this.maxQuality = CameraQuality.p720,
    required this.deviceModel,
    required this.osVersion,
    required this.reason,
    this.supportedCombinations = const [],
  });

  factory CameraCapability.unsupported({
    required String reason,
    String deviceModel = 'Unknown Device',
    String osVersion = 'Unknown OS',
  }) {
    return CameraCapability(
      isDualCameraSupported: false,
      deviceModel: deviceModel,
      osVersion: osVersion,
      reason: reason,
    );
  }

  factory CameraCapability.fromMap(Map<dynamic, dynamic> map) {
    final isSupported = map['isSupported'] as bool? ?? false;
    final maxQualityStr = map['maxSupportedQuality'] as String? ?? '720p';
    final combinationsRaw = map['supportedCombinations'] as List<dynamic>? ?? [];
    final combinations = combinationsRaw.map((e) => e.toString()).toList();

    return CameraCapability(
      isDualCameraSupported: isSupported,
      frontCameraId: map['frontCameraId'] as String?,
      backCameraId: map['backCameraId'] as String?,
      maxQuality: CameraQualityExt.fromString(maxQualityStr),
      deviceModel: map['deviceModel'] as String? ?? 'Mobile Device',
      osVersion: map['osVersion'] as String? ?? '',
      reason: map['reason'] as String? ?? (isSupported ? 'Hardware supports concurrent camera streaming' : 'Concurrent camera capture is not supported by device hardware'),
      supportedCombinations: combinations,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'isSupported': isDualCameraSupported,
      'frontCameraId': frontCameraId,
      'backCameraId': backCameraId,
      'maxSupportedQuality': maxQuality.shortName,
      'deviceModel': deviceModel,
      'osVersion': osVersion,
      'reason': reason,
      'supportedCombinations': supportedCombinations,
    };
  }
}

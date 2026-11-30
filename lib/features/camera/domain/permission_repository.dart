class PermissionStatusResult {
  final bool hasCamera;
  final bool hasMicrophone;
  final bool hasStorage;

  const PermissionStatusResult({
    required this.hasCamera,
    required this.hasMicrophone,
    required this.hasStorage,
  });

  bool get isRecordingReady => hasCamera && hasMicrophone;
}

/// Abstraction for camera, microphone, and storage permissions.
abstract interface class PermissionRepository {
  Future<PermissionStatusResult> checkPermissions();
  Future<PermissionStatusResult> requestRecordingPermissions();
  Future<bool> requestStoragePermissions();
  Future<bool> openSettings();
}

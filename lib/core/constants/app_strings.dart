/// Centralized application-wide string constants.
class AppStrings {
  AppStrings._();

  static const String appName = 'VidiCam';
  static const String galleryAlbumName = 'VidiCam';
  static const String dualCameraChannel = 'com.vidicam/dual_camera';
  static const String dualCameraEventChannel = 'com.vidicam/dual_camera_events';
  static const String recordingsManifestFile = 'recordings_manifest.json';

  // SharedPreferences keys
  static const String prefKeyMode = 'vidicam_pref_mode';
  static const String prefKeyQuality = 'vidicam_pref_quality';
  static const String prefKeyAudio = 'vidicam_pref_audio';
  static const String prefKeyCamera = 'vidicam_pref_camera';
  static const String prefKeyDualLayout = 'vidicam_pref_dual_layout';

  // Common UI strings
  static const String cameraInitializing = 'Initializing camera...';
  static const String cameraHardwareUnavailable = 'Camera Hardware Unavailable';
  static const String enableEmulatorDemoMode = 'Enable Emulator Demo Mode';
  static const String switchToEmulatorDemoMode = 'Switch to Emulator Demo Mode';
  static const String savedToGalleryMessage = 'Video saved to Pictures/VidiCam!';
  static const String exportFailedFallback = 'Failed to export video.';
  static const String permissionsRequiredTitle = 'Camera & Mic Access Required';
}

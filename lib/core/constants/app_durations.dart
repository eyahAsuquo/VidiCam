/// Centralized duration constants for timeouts, timers, and animations.
class AppDurations {
  AppDurations._();

  static const Duration permissionCheckTimeout = Duration(seconds: 4);
  static const Duration permissionRequestTimeout = Duration(seconds: 8);
  static const Duration capabilityCheckTimeout = Duration(seconds: 4);
  static const Duration cameraDiscoveryTimeout = Duration(seconds: 4);
  static const Duration cameraInitTimeout = Duration(seconds: 5);
  static const Duration recordingTimerInterval = Duration(milliseconds: 200);
  static const Duration fastAnimation = Duration(milliseconds: 200);
  static const Duration recordButtonAnimation = Duration(milliseconds: 250);
}

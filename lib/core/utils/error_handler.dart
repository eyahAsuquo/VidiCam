class ErrorHandler {
  ErrorHandler._();

  static String getReadableErrorMessage(dynamic error) {
    if (error == null) return 'An unknown error occurred.';
    final text = error.toString().toLowerCase();

    if (text.contains('cameranotfound') || text.contains('no camera')) {
      return 'No compatible camera found on this device.';
    }
    if (text.contains('permission') || text.contains('accessdenied')) {
      return 'Camera or microphone permission was denied. Please grant permissions in System Settings.';
    }
    if (text.contains('concurrent') || text.contains('multicam') || text.contains('dual')) {
      return 'Dual-camera capture is not supported simultaneously on this hardware configuration.';
    }
    if (text.contains('space') || text.contains('disk full') || text.contains('storage')) {
      return 'Device storage is almost full. Please free up space before recording.';
    }
    if (text.contains('inuse') || text.contains('camera in use')) {
      return 'Camera hardware is currently in use by another application.';
    }
    if (text.contains('busy') || text.contains('interrupt')) {
      return 'Camera stream was interrupted by a system event.';
    }

    return error.toString();
  }
}

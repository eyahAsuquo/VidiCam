enum DualCameraLayout {
  pip,
  split,
}

enum PrimaryCameraSource {
  back,
  front,
}

extension DualCameraLayoutExt on DualCameraLayout {
  String get displayName {
    switch (this) {
      case DualCameraLayout.pip:
        return 'Picture in Picture';
      case DualCameraLayout.split:
        return 'Split Screen';
    }
  }

  String get shortName {
    switch (this) {
      case DualCameraLayout.pip:
        return 'PiP';
      case DualCameraLayout.split:
        return 'Split';
    }
  }
}

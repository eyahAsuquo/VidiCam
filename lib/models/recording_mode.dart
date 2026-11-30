enum RecordingMode {
  single,
  dual,
}

extension RecordingModeExt on RecordingMode {
  String get displayName {
    switch (this) {
      case RecordingMode.single:
        return 'Single';
      case RecordingMode.dual:
        return 'Dual';
    }
  }

  String get description {
    switch (this) {
      case RecordingMode.single:
        return 'Capture with standard front or rear camera';
      case RecordingMode.dual:
        return 'Simultaneous front and rear camera recording';
    }
  }
}

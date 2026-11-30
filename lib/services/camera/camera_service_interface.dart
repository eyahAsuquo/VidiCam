import 'dart:async';
import 'package:vidicam/models/camera_quality.dart';
import 'package:vidicam/models/recording_mode.dart';

enum CameraServiceState {
  uninitialized,
  initializing,
  previewing,
  recording,
  finalizing,
  error,
}

abstract class ICameraService {
  CameraServiceState get state;
  RecordingMode get mode;
  bool get isRecording => state == CameraServiceState.recording;
  Stream<int> get recordingDurationStream; // elapsed milliseconds
  int get currentDurationMs;
  String? get errorMessage;

  Future<void> initialize({
    required CameraQuality quality,
    required bool enableAudio,
  });

  Future<void> startRecording();
  Future<String?> stopRecording(); // returns the completed/temp file path
  Future<void> releaseHardware(); // releases hardware/preview without destroying ChangeNotifier
  Future<void> dispose();
}

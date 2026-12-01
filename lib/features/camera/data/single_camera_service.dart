import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart' as cam;
import 'package:flutter/foundation.dart';
import 'package:vidicam/core/error/error_mapper.dart';
import 'package:vidicam/core/utils/file_utils.dart';
import '../domain/camera_service_interface.dart';
import '../domain/video_composer_repository.dart';
import '../models/camera_quality.dart';
import '../models/recording_mode.dart';
import 'video_composer_service.dart';

class SingleCameraService extends ChangeNotifier implements ICameraService {
  final VideoComposerRepository _composerRepository;

  SingleCameraService({VideoComposerRepository? composerRepository})
      : _composerRepository = composerRepository ?? VideoComposerService();
  cam.CameraController? _controller;
  List<cam.CameraDescription> _availableCameras = [];
  int _selectedCameraIndex = 0;

  CameraServiceState _state = CameraServiceState.uninitialized;
  String? _errorMessage;
  CameraQuality _quality = CameraQuality.p720;
  bool _enableAudio = true;

  bool _isSimulated = false;
  bool _simulatedIsFront = false;
  bool _isFlippingCamera = false;
  final List<String> _recordedSegments = [];

  Timer? _durationTimer;
  int _currentDurationMs = 0;
  final StreamController<int> _durationStreamController =
      StreamController<int>.broadcast();

  DateTime? _recordingStartTime;

  cam.CameraController? get controller => _controller;
  List<cam.CameraDescription> get availableCameras => _availableCameras;
  cam.CameraDescription? get currentCamera =>
      _availableCameras.isNotEmpty ? _availableCameras[_selectedCameraIndex] : null;

  bool get isSimulated => _isSimulated;
  bool get isFlippingCamera => _isFlippingCamera;

  bool get isFrontCamera => _isSimulated
      ? _simulatedIsFront
      : currentCamera?.lensDirection == cam.CameraLensDirection.front;

  @override
  CameraServiceState get state => _state;

  @override
  RecordingMode get mode => RecordingMode.single;

  @override
  bool get isRecording => _state == CameraServiceState.recording;

  @override
  Stream<int> get recordingDurationStream => _durationStreamController.stream;

  @override
  int get currentDurationMs => _currentDurationMs;

  @override
  String? get errorMessage => _errorMessage;

  void enableSimulationMode() {
    _isSimulated = true;
    _state = CameraServiceState.previewing;
    _errorMessage = null;
    notifyListeners();
  }

  @override
  Future<void> initialize({
    required CameraQuality quality,
    required bool enableAudio,
    cam.CameraLensDirection preferredLens = cam.CameraLensDirection.back,
  }) async {
    _isSimulated = false;
    _state = CameraServiceState.initializing;
    _errorMessage = null;
    _quality = quality;
    _enableAudio = enableAudio;
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      _availableCameras = [];
      _state = CameraServiceState.error;
      _errorMessage = 'Test environment: no camera available.';
      notifyListeners();
      return;
    }

    try {
      _availableCameras = await cam.availableCameras().timeout(
        const Duration(seconds: 4),
        onTimeout: () => <cam.CameraDescription>[],
      );
      if (_availableCameras.isEmpty) {
        throw cam.CameraException('NoCameras', 'No camera hardware found on this device or emulator.');
      }

      // Find preferred lens direction index
      final index = _availableCameras.indexWhere(
        (camera) => camera.lensDirection == preferredLens,
      );
      _selectedCameraIndex = index != -1 ? index : 0;

      await _initControllerWithSelected();
    } catch (e) {
      _state = CameraServiceState.error;
      _errorMessage = ErrorMapper.getReadableErrorMessage(e);
      notifyListeners();
    }
  }

  Future<void> _initControllerWithSelected({bool keepRecordingState = false}) async {
    if (_controller != null) {
      await _controller!.dispose();
      _controller = null;
    }

    if (_availableCameras.isEmpty) {
      _state = CameraServiceState.error;
      _errorMessage = 'No camera description available to initialize.';
      notifyListeners();
      return;
    }

    final cameraDesc = _availableCameras[_selectedCameraIndex];
    final controller = cam.CameraController(
      cameraDesc,
      _quality.toResolutionPreset(),
      enableAudio: _enableAudio,
      imageFormatGroup: cam.ImageFormatGroup.jpeg,
    );

    _controller = controller;

    try {
      await controller.initialize().timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          throw cam.CameraException('Timeout', 'Camera initialization timed out.');
        },
      );
      try {
        await controller.prepareForVideoRecording();
      } catch (_) {
        // Not all platforms implement pre-warming; safe to ignore.
      }
      if (!keepRecordingState) {
        _state = CameraServiceState.previewing;
      }
      _errorMessage = null;
      notifyListeners();
    } catch (e) {
      _state = CameraServiceState.error;
      _errorMessage = ErrorMapper.getReadableErrorMessage(e);
      notifyListeners();
    }
  }

  /// Switches between front and rear cameras.
  /// If called while recording, seamlessly cuts the current segment, flips the
  /// lens, and resumes recording in the same take (merged on stop).
  Future<void> switchCamera() async {
    if (_isSimulated) {
      _simulatedIsFront = !_simulatedIsFront;
      notifyListeners();
      return;
    }

    if (_availableCameras.length < 2 || _isFlippingCamera) return;

    if (!isRecording) {
      _selectedCameraIndex =
          (_selectedCameraIndex + 1) % _availableCameras.length;
      await _initControllerWithSelected();
      return;
    }

    if (_controller == null) return;
    _isFlippingCamera = true;
    notifyListeners();

    try {
      final segmentFile = await _controller!.stopVideoRecording();
      _recordedSegments.add(segmentFile.path);

      _selectedCameraIndex =
          (_selectedCameraIndex + 1) % _availableCameras.length;
      await _initControllerWithSelected(keepRecordingState: true);

      if (_controller != null && _controller!.value.isInitialized) {
        await _controller!.startVideoRecording();
      }
    } catch (e) {
      _stopTimer();
      _state = CameraServiceState.error;
      _errorMessage = ErrorMapper.getReadableErrorMessage(e);
    } finally {
      _isFlippingCamera = false;
      notifyListeners();
    }
  }

  @override
  Future<void> startRecording() async {
    if (isRecording) return;

    _recordedSegments.clear();

    if (_isSimulated) {
      _currentDurationMs = 0;
      _recordingStartTime = DateTime.now();
      _state = CameraServiceState.recording;
      notifyListeners();
      _startTimer();
      return;
    }

    if (_controller == null || !_controller!.value.isInitialized) {
      return;
    }

    try {
      _currentDurationMs = 0;
      _recordingStartTime = DateTime.now();
      _state = CameraServiceState.recording;
      notifyListeners();
      _startTimer();

      await _controller!.startVideoRecording();
    } catch (e) {
      _stopTimer();
      _state = CameraServiceState.error;
      _errorMessage = ErrorMapper.getReadableErrorMessage(e);
      notifyListeners();
      rethrow;
    }
  }

  @override
  Future<String?> stopRecording() async {
    if (!isRecording) return null;

    _stopTimer();
    _state = CameraServiceState.finalizing;
    notifyListeners();

    if (_isSimulated) {
      try {
        final tempPath = await FileUtils.generateTempFilePath(mode: RecordingMode.single);
        final file = File(tempPath);
        await file.writeAsBytes(_createSimulatedMp4Bytes());

        final finalizedFile = await FileUtils.finalizeRecordingFile(
          tempPath: file.path,
          mode: RecordingMode.single,
        );

        _state = CameraServiceState.previewing;
        notifyListeners();

        return finalizedFile.path;
      } catch (e) {
        _state = CameraServiceState.error;
        _errorMessage = 'Failed to generate simulated recording: $e';
        notifyListeners();
        return null;
      }
    }

    if (_controller == null) return null;

    try {
      final xFile = await _controller!.stopVideoRecording();
      _recordedSegments.add(xFile.path);

      late final File finalizedFile;
      if (_recordedSegments.length == 1) {
        finalizedFile = await FileUtils.finalizeRecordingFile(
          tempPath: _recordedSegments.first,
          mode: RecordingMode.single,
        );
      } else {
        final mergedTempPath =
            await FileUtils.generateTempFilePath(mode: RecordingMode.single);
        await _composerRepository.mergeSegments(
          segmentPaths: List<String>.from(_recordedSegments),
          outputPath: mergedTempPath,
        );
        for (final seg in _recordedSegments) {
          final f = File(seg);
          if (await f.exists()) {
            await f.delete();
          }
        }
        finalizedFile = await FileUtils.finalizeRecordingFile(
          tempPath: mergedTempPath,
          mode: RecordingMode.single,
        );
      }

      _recordedSegments.clear();
      _state = CameraServiceState.previewing;
      notifyListeners();

      return finalizedFile.path;
    } catch (e) {
      _recordedSegments.clear();
      _state = CameraServiceState.error;
      _errorMessage = ErrorMapper.getReadableErrorMessage(e);
      notifyListeners();
      return null;
    }
  }

  List<int> _createSimulatedMp4Bytes() {
    return <int>[
      0x00, 0x00, 0x00, 0x20, 0x66, 0x74, 0x79, 0x70,
      0x69, 0x73, 0x6f, 0x6d, 0x00, 0x00, 0x02, 0x00,
      0x69, 0x73, 0x6f, 0x6d, 0x69, 0x73, 0x6f, 0x32,
      0x61, 0x76, 0x63, 0x31, 0x6d, 0x70, 0x34, 0x31,
      0x00, 0x00, 0x00, 0x10, 0x6d, 0x64, 0x61, 0x74,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x6C, 0x6d, 0x6f, 0x6f, 0x76,
      0x00, 0x00, 0x00, 0x64, 0x6d, 0x76, 0x68, 0x64,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0xe8,
      0x00, 0x00, 0x03, 0xe8, 0x00, 0x01, 0x00, 0x00,
      0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00, 0x40, 0x00, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x02,
    ];
  }

  void _startTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) {
      if (_recordingStartTime != null) {
        _currentDurationMs =
            DateTime.now().difference(_recordingStartTime!).inMilliseconds;
        _durationStreamController.add(_currentDurationMs);
        notifyListeners();
      }
    });
  }

  void _stopTimer() {
    _durationTimer?.cancel();
    _durationTimer = null;
  }

  @override
  Future<void> releaseHardware() async {
    _stopTimer();
    if (_controller != null) {
      await _controller!.dispose();
      _controller = null;
    }
    _state = CameraServiceState.uninitialized;
  }

  @override
  Future<void> dispose() async {
    await releaseHardware();
    await _durationStreamController.close();
    super.dispose();
  }
}

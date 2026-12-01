import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vidicam/core/constants/app_strings.dart';
import 'package:vidicam/core/error/error_mapper.dart';
import 'package:vidicam/core/utils/file_utils.dart';
import '../domain/camera_service_interface.dart';
import '../models/camera_capability.dart';
import '../models/camera_quality.dart';
import '../models/dual_camera_layout.dart';
import '../models/recording_mode.dart';

class DualCameraService extends ChangeNotifier implements ICameraService {
  static const MethodChannel _channel =
      MethodChannel(AppStrings.dualCameraChannel);
  static const EventChannel _eventChannel =
      EventChannel(AppStrings.dualCameraEventChannel);

  CameraServiceState _state = CameraServiceState.uninitialized;
  CameraCapability? _capability;
  String? _errorMessage;

  int? _primaryTextureId;
  int? _secondaryTextureId;
  int _previewWidth = 1280;
  int _previewHeight = 720;

  DualCameraLayout _activeLayout = DualCameraLayout.pip;
  PrimaryCameraSource _primaryCamera = PrimaryCameraSource.back;
  CameraQuality _quality = CameraQuality.p720;
  bool _enableAudio = true;

  Timer? _durationTimer;
  int _currentDurationMs = 0;
  final StreamController<int> _durationStreamController =
      StreamController<int>.broadcast();

  String? _activeTempRecordingPath;
  DateTime? _recordingStartTime;
  StreamSubscription? _eventSubscription;

  CameraCapability? get capability => _capability;
  int? get primaryTextureId => _primaryTextureId;
  int? get secondaryTextureId => _secondaryTextureId;
  int get previewWidth => _previewWidth;
  int get previewHeight => _previewHeight;
  DualCameraLayout get activeLayout => _activeLayout;
  PrimaryCameraSource get primaryCamera => _primaryCamera;

  @override
  CameraServiceState get state => _state;

  @override
  RecordingMode get mode => RecordingMode.dual;

  @override
  bool get isRecording => _state == CameraServiceState.recording;

  @override
  Stream<int> get recordingDurationStream => _durationStreamController.stream;

  @override
  int get currentDurationMs => _currentDurationMs;

  @override
  String? get errorMessage => _errorMessage;

  /// Queries the device for hardware concurrent-camera capability
  Future<CameraCapability> checkCapability() async {
    try {
      if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
        _capability = CameraCapability.unsupported(
          reason: 'Concurrent camera capture is not available in test environment.',
        );
        notifyListeners();
        return _capability!;
      }

      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>('checkDualCameraCapability');
      if (result != null) {
        _capability = CameraCapability.fromMap(result);
      } else {
        _capability = CameraCapability.unsupported(
          reason: 'Native platform did not return camera capabilities.',
        );
      }
    } on PlatformException catch (e) {
      _capability = CameraCapability.unsupported(
        reason: 'Capability check error: ${e.message}',
      );
    } catch (e) {
      _capability = CameraCapability.unsupported(
        reason: 'Dual camera capability query failed: $e',
      );
    }
    notifyListeners();
    return _capability!;
  }

  @override
  Future<void> initialize({
    required CameraQuality quality,
    required bool enableAudio,
    DualCameraLayout layout = DualCameraLayout.pip,
    PrimaryCameraSource primaryCamera = PrimaryCameraSource.back,
  }) async {
    _state = CameraServiceState.initializing;
    _errorMessage = null;
    _quality = quality;
    _enableAudio = enableAudio;
    _activeLayout = layout;
    _primaryCamera = primaryCamera;
    notifyListeners();

    try {
      // 1. Verify capability first
      final cap = _capability ?? await checkCapability();
      if (!cap.isDualCameraSupported) {
        throw PlatformException(
          code: 'UNSUPPORTED_HARDWARE',
          message: cap.reason,
        );
      }

      // 2. Listen to native events (errors, interruptions, drops)
      _listenToNativeEvents();

      // 3. Initialize native concurrent camera session and obtain texture IDs
      final response = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'initializeDualCamera',
        {
          'layout': _activeLayout.name,
          'primaryCamera': _primaryCamera.name,
          'quality': _quality.shortName,
          'enableAudio': _enableAudio,
        },
      );

      if (response != null && response['success'] == true) {
        _primaryTextureId = (response['primaryTextureId'] as num?)?.toInt();
        _secondaryTextureId = (response['secondaryTextureId'] as num?)?.toInt();
        _previewWidth = (response['previewWidth'] as num?)?.toInt() ?? 1280;
        _previewHeight = (response['previewHeight'] as num?)?.toInt() ?? 720;

        _state = CameraServiceState.previewing;
        _errorMessage = null;
        notifyListeners();
      } else {
        final err = response?['error'] as String? ?? 'Dual-camera session failed to start.';
        throw PlatformException(code: 'INIT_FAILED', message: err);
      }
    } catch (e) {
      _state = CameraServiceState.error;
      _errorMessage = ErrorMapper.getReadableErrorMessage(e);
      notifyListeners();
    }
  }

  /// Change between PiP and Split Screen layouts
  Future<void> setLayout(DualCameraLayout layout) async {
    if (_activeLayout == layout) return;
    _activeLayout = layout;
    notifyListeners();

    try {
      await _channel.invokeMethod('setLayout', {
        'layout': _activeLayout.name,
        'primaryCamera': _primaryCamera.name,
      });
    } catch (e) {
      debugPrint('Error updating native dual-camera layout: $e');
    }
  }

  /// Swap primary and secondary camera positions
  Future<void> swapCameras() async {
    _primaryCamera = _primaryCamera == PrimaryCameraSource.back
        ? PrimaryCameraSource.front
        : PrimaryCameraSource.back;
    notifyListeners();

    try {
      await _channel.invokeMethod('setLayout', {
        'layout': _activeLayout.name,
        'primaryCamera': _primaryCamera.name,
      });
    } catch (e) {
      debugPrint('Error swapping native dual-camera roles: $e');
    }
  }

  @override
  Future<void> startRecording() async {
    if (_state != CameraServiceState.previewing || isRecording) return;

    try {
      _currentDurationMs = 0;
      _activeTempRecordingPath =
          await FileUtils.generateTempFilePath(mode: RecordingMode.dual);

      final result = await _channel.invokeMethod<bool>(
        'startRecording',
        {
          'outputPath': _activeTempRecordingPath,
          'layout': _activeLayout.name,
          'primaryCamera': _primaryCamera.name,
          'quality': _quality.shortName,
          'enableAudio': _enableAudio,
        },
      );

      if (result == true) {
        _recordingStartTime = DateTime.now();
        _state = CameraServiceState.recording;
        notifyListeners();
        _startTimer();
      } else {
        throw Exception('Native dual-camera recording failed to start.');
      }
    } catch (e) {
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

    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'stopRecording',
      );

      final nativeOutputPath =
          result?['outputPath'] as String? ?? _activeTempRecordingPath;

      if (nativeOutputPath == null || !await File(nativeOutputPath).exists()) {
        throw FileSystemException('Dual recording output file missing', nativeOutputPath);
      }

      // Finalize temporary file into persistent completed directory
      final finalizedFile = await FileUtils.finalizeRecordingFile(
        tempPath: nativeOutputPath,
        mode: RecordingMode.dual,
      );

      _state = CameraServiceState.previewing;
      _activeTempRecordingPath = null;
      notifyListeners();

      return finalizedFile.path;
    } catch (e) {
      _state = CameraServiceState.error;
      _errorMessage = ErrorMapper.getReadableErrorMessage(e);
      notifyListeners();
      return null;
    }
  }

  void _listenToNativeEvents() {
    _eventSubscription?.cancel();
    _eventSubscription = _eventChannel.receiveBroadcastStream().listen(
      (event) {
        if (event is Map) {
          final eventType = event['type'] as String?;
          if (eventType == 'error') {
            _state = CameraServiceState.error;
            _errorMessage = event['message'] as String? ?? 'Camera stream failure';
            notifyListeners();
          } else if (eventType == 'interrupted') {
            _state = CameraServiceState.error;
            _errorMessage = 'Dual-camera session was interrupted.';
            notifyListeners();
          }
        }
      },
      onError: (err) {
        debugPrint('Dual-camera event error: $err');
      },
    );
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
    await _eventSubscription?.cancel();
    _eventSubscription = null;

    try {
      await _channel.invokeMethod('disposeDualCamera');
    } catch (_) {}

    _primaryTextureId = null;
    _secondaryTextureId = null;
    _state = CameraServiceState.uninitialized;
  }

  @override
  Future<void> dispose() async {
    await releaseHardware();
    await _durationStreamController.close();
    super.dispose();
  }
}

import 'dart:async';
import 'package:flutter/widgets.dart';
import '../models/camera_capability.dart';
import '../models/camera_quality.dart';
import '../models/dual_camera_layout.dart';
import '../models/recording_item.dart';
import '../models/recording_mode.dart';
import '../services/camera/camera_service_interface.dart';
import '../services/camera/dual_camera_service.dart';
import '../services/camera/single_camera_service.dart';
import '../services/permission/permission_service.dart';
import '../services/settings/settings_service.dart';
import '../services/storage/video_library_service.dart';

/// Provider that coordinates camera services, hardware capabilities,
/// recording state, and user recording preferences.
class CameraProvider extends ChangeNotifier {
  final SingleCameraService _singleCameraService;
  final DualCameraService _dualCameraService;

  RecordingMode _mode = RecordingMode.single;
  DualCameraLayout _dualLayout = DualCameraLayout.pip;
  CameraQuality _quality = CameraQuality.p720;
  bool _audioEnabled = true;

  bool _isPermissionsGranted = false;
  bool _isCheckingPermissions = true;
  CameraCapability? _capability;
  bool _isInitializingCamera = false;

  int _recordingDurationMs = 0;
  StreamSubscription<int>? _durationSubscription;

  CameraProvider({
    SingleCameraService? singleCameraService,
    DualCameraService? dualCameraService,
  })  : _singleCameraService = singleCameraService ?? SingleCameraService(),
        _dualCameraService = dualCameraService ?? DualCameraService() {
    _singleCameraService.addListener(_onServiceUpdated);
    _dualCameraService.addListener(_onServiceUpdated);
  }

  // Getters
  SingleCameraService get singleCameraService => _singleCameraService;
  DualCameraService get dualCameraService => _dualCameraService;
  RecordingMode get mode => _mode;
  DualCameraLayout get dualLayout => _dualLayout;
  CameraQuality get quality => _quality;
  bool get audioEnabled => _audioEnabled;
  bool get isPermissionsGranted => _isPermissionsGranted;
  bool get isCheckingPermissions => _isCheckingPermissions;
  CameraCapability? get capability => _capability;
  bool get isInitializingCamera => _isInitializingCamera;
  int get recordingDurationMs => _recordingDurationMs;

  bool get isRecording => _mode == RecordingMode.single
      ? _singleCameraService.isRecording
      : _dualCameraService.isRecording;

  ICameraService get activeService =>
      _mode == RecordingMode.single ? _singleCameraService : _dualCameraService;

  void _onServiceUpdated() {
    notifyListeners();
  }

  /// Initial setup: verifies permissions, loads settings, queries dual-cam capability,
  /// and initializes the active camera.
  Future<void> setup({
    required SettingsService settingsService,
    required PermissionService permissionService,
  }) async {
    _isCheckingPermissions = true;
    notifyListeners();

    try {
      // 1. Check existing permissions safely with timeout
      final permStatus = await permissionService
          .checkPermissions()
          .timeout(const Duration(seconds: 4), onTimeout: () {
        return const PermissionStatusResult(
          hasCamera: false,
          hasMicrophone: false,
          hasStorage: true,
        );
      });

      if (!permStatus.isRecordingReady) {
        final req = await permissionService
            .requestRecordingPermissions()
            .timeout(const Duration(seconds: 8), onTimeout: () {
          return const PermissionStatusResult(
            hasCamera: false,
            hasMicrophone: false,
            hasStorage: true,
          );
        });
        _isPermissionsGranted = req.isRecordingReady;
      } else {
        _isPermissionsGranted = true;
      }

      // 2. Load preferences
      final settings = settingsService.settings;
      _mode = settings.defaultMode;
      _quality = settings.defaultQuality;
      _audioEnabled = settings.audioEnabled;
      _dualLayout = settings.defaultDualLayout;

      // 3. Query dual-camera hardware capability safely
      try {
        _capability = await _dualCameraService
            .checkCapability()
            .timeout(const Duration(seconds: 4), onTimeout: () {
          return CameraCapability.unsupported(
            reason: 'Concurrent camera capability discovery timed out.',
          );
        });
      } catch (e) {
        _capability = CameraCapability.unsupported(
          reason: 'Concurrent camera discovery error: $e',
        );
      }

      // Fallback if user preference was dual but hardware unsupported
      if (_mode == RecordingMode.dual && !(_capability?.isDualCameraSupported ?? false)) {
        _mode = RecordingMode.single;
      }
    } catch (e) {
      debugPrint('Error in CameraProvider.setup: $e');
    } finally {
      _isCheckingPermissions = false;
      notifyListeners();
    }

    if (_isPermissionsGranted) {
      await initializeActiveCamera();
    }
  }

  /// Initializes or re-initializes the active camera pipeline.
  Future<void> initializeActiveCamera() async {
    if (_isInitializingCamera) return;
    _isInitializingCamera = true;
    _durationSubscription?.cancel();
    notifyListeners();

    try {
      if (_mode == RecordingMode.single) {
        await _singleCameraService.initialize(
          quality: _quality,
          enableAudio: _audioEnabled,
        );
        _durationSubscription =
            _singleCameraService.recordingDurationStream.listen((ms) {
          _recordingDurationMs = ms;
          notifyListeners();
        });
      } else {
        if (_capability != null && _capability!.isDualCameraSupported) {
          await _dualCameraService.initialize(
            quality: _quality,
            enableAudio: _audioEnabled,
            layout: _dualLayout,
          );
          _durationSubscription =
              _dualCameraService.recordingDurationStream.listen((ms) {
            _recordingDurationMs = ms;
            notifyListeners();
          });
        }
      }
    } catch (e) {
      debugPrint('Error initializing active camera in CameraProvider: $e');
    } finally {
      _isInitializingCamera = false;
      notifyListeners();
    }
  }

  Future<void> disposeCurrentCamera() async {
    _durationSubscription?.cancel();
    if (_mode == RecordingMode.single) {
      await _singleCameraService.releaseHardware();
    } else {
      await _dualCameraService.releaseHardware();
    }
  }

  /// Switches between Single and Dual camera recording modes.
  Future<void> switchMode(RecordingMode newMode) async {
    if (_mode == newMode || isRecording) return;

    await disposeCurrentCamera();
    _mode = newMode;
    notifyListeners();
    await initializeActiveCamera();
  }

  /// Updates recording quality.
  Future<void> setQuality(CameraQuality quality) async {
    if (_quality == quality) return;
    _quality = quality;
    notifyListeners();
    await initializeActiveCamera();
  }

  /// Toggles microphone audio on/off.
  Future<void> toggleAudio([bool? enabled]) async {
    _audioEnabled = enabled ?? !_audioEnabled;
    notifyListeners();
    await initializeActiveCamera();
  }

  /// Updates dual camera preview layout.
  void setDualLayout(DualCameraLayout layout) {
    _dualLayout = layout;
    _dualCameraService.setLayout(layout);
    notifyListeners();
  }

  /// Switches front/back camera in single mode.
  Future<void> switchCamera() async {
    if (_mode == RecordingMode.single) {
      await _singleCameraService.switchCamera();
    }
  }

  /// Starts recording on the active pipeline.
  Future<void> startRecording() async {
    if (isRecording) return;

    _recordingDurationMs = 0;
    notifyListeners();

    if (_mode == RecordingMode.single) {
      await _singleCameraService.startRecording();
    } else {
      if (_capability == null || !_capability!.isDualCameraSupported) {
        throw StateError('Dual-camera is not supported on this device.');
      }
      await _dualCameraService.startRecording();
    }
    notifyListeners();
  }

  /// Stops recording and persists the video item to the video library.
  Future<RecordingItem?> stopRecording(VideoLibraryService libraryService) async {
    if (!isRecording) return null;

    final path = _mode == RecordingMode.single
        ? await _singleCameraService.stopRecording()
        : await _dualCameraService.stopRecording();

    notifyListeners();

    if (path != null) {
      final item = await libraryService.addRecording(
        filePath: path,
        mode: _mode,
        layout: _mode == RecordingMode.dual ? _dualLayout : null,
        durationMs: _recordingDurationMs,
        width: _quality.width,
        height: _quality.height,
      );
      return item;
    }
    return null;
  }

  /// Enables emulator demo simulation mode.
  void enableSimulationMode() {
    _singleCameraService.enableSimulationMode();
    notifyListeners();
  }

  /// Retries camera hardware detection.
  Future<void> retryCameraDetection() async {
    await initializeActiveCamera();
  }

  /// Handles Flutter app lifecycle state changes.
  void handleLifecycleState(AppLifecycleState state) {
    if (!_isPermissionsGranted) return;

    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      disposeCurrentCamera();
    } else if (state == AppLifecycleState.resumed) {
      initializeActiveCamera();
    }
  }

  @override
  void dispose() {
    _singleCameraService.removeListener(_onServiceUpdated);
    _dualCameraService.removeListener(_onServiceUpdated);
    _durationSubscription?.cancel();
    _singleCameraService.dispose();
    _dualCameraService.dispose();
    super.dispose();
  }
}

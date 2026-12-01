import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:vidicam/core/constants/app_durations.dart';
import 'package:vidicam/core/error/error_mapper.dart';
import 'package:vidicam/core/error/failure.dart';
import 'package:vidicam/core/utils/file_utils.dart';
import 'package:vidicam/features/library/controllers/library_controller.dart';
import 'package:vidicam/features/library/models/recording_item.dart';
import 'package:vidicam/features/settings/controllers/settings_controller.dart';
import 'package:vidicam/features/settings/models/app_settings.dart';
import '../data/dual_camera_service.dart';
import '../data/single_camera_service.dart';
import '../data/video_composer_service.dart';
import '../domain/camera_service_interface.dart';
import '../domain/permission_repository.dart';
import '../domain/video_composer_repository.dart';
import '../models/camera_capability.dart';
import '../models/camera_quality.dart';
import '../models/dual_camera_layout.dart';
import '../models/recording_mode.dart';

enum UniversalDualStep {
  step1Main,
  step2Reaction,
  compositing,
}

/// Unified ChangeNotifier controller coordinating camera services, permissions,
/// hardware capabilities, and recording lifecycle.
class CameraController extends ChangeNotifier {
  final PermissionRepository permissionRepository;
  final SingleCameraService _singleCameraService;
  final DualCameraService _dualCameraService;
  final VideoComposerRepository _videoComposerRepository;

  RecordingMode _mode = RecordingMode.single;
  DualCameraLayout _dualLayout = DualCameraLayout.pip;
  CameraQuality _quality = CameraQuality.p720;
  bool _audioEnabled = true;

  bool _isPermissionsGranted = false;
  bool _isCheckingPermissions = true;
  CameraCapability? _capability;
  bool _isInitializingCamera = false;
  bool _isRecordTransitioning = false;
  CameraFailure? _failure;

  UniversalDualStep _universalDualStep = UniversalDualStep.step1Main;
  String? _dualStep1Path;
  int _dualStep1DurationMs = 0;

  int _recordingDurationMs = 0;
  StreamSubscription<int>? _durationSubscription;

  CameraController({
    required this.permissionRepository,
    SingleCameraService? singleCameraService,
    DualCameraService? dualCameraService,
    VideoComposerRepository? videoComposerRepository,
  })  : _singleCameraService = singleCameraService ?? SingleCameraService(),
        _dualCameraService = dualCameraService ?? DualCameraService(),
        _videoComposerRepository =
            videoComposerRepository ?? VideoComposerService() {
    _singleCameraService.addListener(_onServiceUpdated);
    _dualCameraService.addListener(_onServiceUpdated);
  }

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
  bool get isRecordTransitioning => _isRecordTransitioning;
  CameraFailure? get failure => _failure;
  int get recordingDurationMs => _recordingDurationMs;

  bool get isRecording => (_mode == RecordingMode.single || isUniversalDualMode)
      ? _singleCameraService.isRecording
      : _dualCameraService.isRecording;

  bool get isDualSupported => _capability?.isDualCameraSupported ?? false;
  bool get isUniversalDualMode =>
      _mode == RecordingMode.dual && !isDualSupported;
  UniversalDualStep get universalDualStep => _universalDualStep;
  String? get dualStep1Path => _dualStep1Path;

  ICameraService get activeService =>
      (_mode == RecordingMode.single || isUniversalDualMode)
          ? _singleCameraService
          : _dualCameraService;

  void _onServiceUpdated() {
    notifyListeners();
  }

  /// Initial setup: verifies permissions, loads preferences, queries dual-camera
  /// capability, and initializes the active camera.
  Future<void> setup(SettingsController settingsController) async {
    _isCheckingPermissions = true;
    _failure = null;
    notifyListeners();

    try {
      final permStatus = await permissionRepository
          .checkPermissions()
          .timeout(AppDurations.permissionCheckTimeout, onTimeout: () {
        return const PermissionStatusResult(
          hasCamera: false,
          hasMicrophone: false,
          hasStorage: true,
        );
      });

      if (!permStatus.isRecordingReady) {
        final req = await permissionRepository
            .requestRecordingPermissions()
            .timeout(AppDurations.permissionRequestTimeout, onTimeout: () {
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

      final settings = settingsController.settings;
      _mode = settings.defaultMode;
      _quality = settings.defaultQuality;
      _audioEnabled = settings.audioEnabled;
      _dualLayout = settings.defaultDualLayout;

      try {
        _capability = await _dualCameraService
            .checkCapability()
            .timeout(AppDurations.capabilityCheckTimeout, onTimeout: () {
          return CameraCapability.unsupported(
            reason: 'Concurrent camera capability discovery timed out.',
          );
        });
      } catch (e) {
        _capability = CameraCapability.unsupported(
          reason: 'Concurrent camera discovery error: $e',
        );
      }

      if (_mode == RecordingMode.dual && !isDualSupported) {
        _mode = RecordingMode.single;
      }
    } catch (e) {
      _failure = ErrorMapper.toCameraFailure(e);
      debugPrint('Error in CameraController.setup: $e');
    } finally {
      _isCheckingPermissions = false;
      notifyListeners();
    }

    if (_isPermissionsGranted) {
      await initializeActiveCamera();
    }
  }

  Future<void> initializeActiveCamera() async {
    if (_isInitializingCamera) return;
    _isInitializingCamera = true;
    _failure = null;
    notifyListeners();
    await _durationSubscription?.cancel();

    try {
      if (_mode == RecordingMode.single || isUniversalDualMode) {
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
    } catch (e) {
      _failure = ErrorMapper.toCameraFailure(e);
      debugPrint('Error initializing active camera: $e');
    } finally {
      _isInitializingCamera = false;
      notifyListeners();
    }
  }

  Future<void> releaseCurrentCamera() async {
    await _durationSubscription?.cancel();
    _durationSubscription = null;
    if (_mode == RecordingMode.single || isUniversalDualMode) {
      await _singleCameraService.releaseHardware();
    } else {
      await _dualCameraService.releaseHardware();
    }
  }

  Future<void> switchMode(RecordingMode newMode) async {
    if (_mode == newMode || isRecording) return;

    await cancelUniversalDualStep1(notify: false);
    await releaseCurrentCamera();
    _mode = newMode;
    notifyListeners();
    await initializeActiveCamera();
  }

  Future<void> setQuality(CameraQuality quality) async {
    _quality = quality;
    notifyListeners();
    await initializeActiveCamera();
  }

  Future<void> toggleAudio() async {
    _audioEnabled = !_audioEnabled;
    notifyListeners();
    await initializeActiveCamera();
  }

  void applySettings(AppSettings updated) {
    _quality = updated.defaultQuality;
    _audioEnabled = updated.audioEnabled;
    _dualLayout = updated.defaultDualLayout;
    notifyListeners();
  }

  Future<void> setDualLayout(DualCameraLayout layout) async {
    _dualLayout = layout;
    await _dualCameraService.setLayout(layout);
    notifyListeners();
  }

  Future<void> switchSingleCamera() async {
    await _singleCameraService.switchCamera();
  }

  Future<void> swapDualCameras() async {
    await _dualCameraService.swapCameras();
  }

  void enableSimulationMode() {
    _singleCameraService.enableSimulationMode();
  }

  Future<bool> openAppSettingsPage() => permissionRepository.openSettings();

  Future<void> requestPermissionsAndStart() async {
    final req = await permissionRepository.requestRecordingPermissions();
    if (req.isRecordingReady) {
      _isPermissionsGranted = true;
      notifyListeners();
      await initializeActiveCamera();
    } else {
      await permissionRepository.openSettings();
    }
  }

  Future<void> cancelUniversalDualStep1({bool notify = true}) async {
    final oldPath = _dualStep1Path;
    _dualStep1Path = null;
    _dualStep1DurationMs = 0;
    _universalDualStep = UniversalDualStep.step1Main;
    if (oldPath != null) {
      final f = File(oldPath);
      if (await f.exists()) {
        await f.delete();
      }
    }
    if (notify) notifyListeners();
  }

  /// Starts recording when idle; returns `null`.
  /// Stops recording when active, persists to [LibraryController], and returns the [RecordingItem].
  Future<RecordingItem?> toggleRecording(LibraryController libraryController) async {
    if (_isRecordTransitioning ||
        _universalDualStep == UniversalDualStep.compositing) {
      return null;
    }
    _isRecordTransitioning = true;
    _failure = null;

    try {
      if (isUniversalDualMode) {
        return await _toggleUniversalDualRecording(libraryController);
      }

      if (isRecording) {
        final path = _mode == RecordingMode.single
            ? await _singleCameraService.stopRecording()
            : await _dualCameraService.stopRecording();

        if (path == null) return null;

        return await libraryController.addRecording(
          filePath: path,
          mode: _mode,
          layout: _mode == RecordingMode.dual ? _dualLayout : null,
          durationMs: _recordingDurationMs,
          width: _quality.width,
          height: _quality.height,
        );
      } else {
        _recordingDurationMs = 0;
        notifyListeners();

        if (_mode == RecordingMode.single) {
          await _singleCameraService.startRecording();
        } else {
          await _dualCameraService.startRecording();
        }
        notifyListeners();
        return null;
      }
    } catch (e) {
      _failure = ErrorMapper.toCameraFailure(e);
      notifyListeners();
      rethrow;
    } finally {
      _isRecordTransitioning = false;
    }
  }

  Future<RecordingItem?> _toggleUniversalDualRecording(
      LibraryController libraryController) async {
    if (isRecording) {
      final path = await _singleCameraService.stopRecording();
      if (path == null) return null;

      if (_universalDualStep == UniversalDualStep.step1Main) {
        _dualStep1Path = path;
        _dualStep1DurationMs = _recordingDurationMs;
        _universalDualStep = UniversalDualStep.step2Reaction;
        notifyListeners();
        // Flip automatically to the opposite lens for Step 2 reaction
        await _singleCameraService.switchCamera();
        return null;
      }

      // Step 2 finished -> composite Main + Reaction into PiP / Split MP4
      final mainPath = _dualStep1Path;
      if (mainPath == null) return null;

      _universalDualStep = UniversalDualStep.compositing;
      notifyListeners();

      final composedTempPath = await FileUtils.generateTempFilePath(
        mode: RecordingMode.dual,
      );
      await _videoComposerRepository.composeDualVideo(
        mainPath: mainPath,
        reactionPath: path,
        outputPath: composedTempPath,
        layout: _dualLayout,
      );

      final finalizedFile = await FileUtils.finalizeRecordingFile(
        tempPath: composedTempPath,
        mode: RecordingMode.dual,
      );

      // Clean up intermediate step files
      for (final temp in [mainPath, path]) {
        final f = File(temp);
        if (await f.exists()) {
          await f.delete();
        }
      }

      final totalDurationMs = _dualStep1DurationMs > _recordingDurationMs
          ? _dualStep1DurationMs
          : _recordingDurationMs;

      _dualStep1Path = null;
      _dualStep1DurationMs = 0;
      _universalDualStep = UniversalDualStep.step1Main;
      notifyListeners();

      return await libraryController.addRecording(
        filePath: finalizedFile.path,
        mode: RecordingMode.dual,
        layout: _dualLayout,
        durationMs: totalDurationMs,
        width: _quality.width,
        height: _quality.height,
      );
    } else {
      _recordingDurationMs = 0;
      notifyListeners();
      await _singleCameraService.startRecording();
      notifyListeners();
      return null;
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

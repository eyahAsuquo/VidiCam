import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/models/camera_capability.dart';
import 'package:vidicam/models/camera_quality.dart';
import 'package:vidicam/models/dual_camera_layout.dart';
import 'package:vidicam/models/recording_mode.dart';
import 'package:vidicam/services/camera/camera_service_interface.dart';
import 'package:vidicam/services/camera/dual_camera_service.dart';
import 'package:vidicam/services/camera/single_camera_service.dart';
import 'package:vidicam/services/permission/permission_service.dart';
import 'package:vidicam/services/settings/settings_service.dart';
import 'package:vidicam/services/storage/video_library_service.dart';
import 'package:vidicam/ui/screens/library/video_library_screen.dart';
import 'package:vidicam/ui/screens/review/video_review_screen.dart';
import 'package:vidicam/ui/screens/settings/settings_screen.dart';
import 'package:provider/provider.dart';
import 'widgets/camera_controls.dart';
import 'widgets/capability_notice_banner.dart';
import 'widgets/pip_dual_preview.dart';
import 'widgets/recording_timer_badge.dart';
import 'widgets/split_dual_preview.dart';

class CameraScreen extends StatefulWidget {
  final VideoLibraryService? libraryService;
  final SettingsService? settingsService;
  final PermissionService? permissionService;

  const CameraScreen({
    super.key,
    this.libraryService,
    this.settingsService,
    this.permissionService,
  });

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  SettingsService get _settingsService =>
      widget.settingsService ?? Provider.of<SettingsService>(context, listen: false);

  VideoLibraryService get _libraryService =>
      widget.libraryService ?? Provider.of<VideoLibraryService>(context, listen: false);

  PermissionService get _permissionService =>
      widget.permissionService ?? Provider.of<PermissionService>(context, listen: false);
  late SingleCameraService _singleCameraService;
  late DualCameraService _dualCameraService;

  RecordingMode _mode = RecordingMode.single;
  DualCameraLayout _dualLayout = DualCameraLayout.pip;
  CameraQuality _quality = CameraQuality.p720;
  bool _audioEnabled = true;

  bool _isPermissionsGranted = false;
  bool _isCheckingPermissions = true;
  CameraCapability? _capability;
  bool _isInitializingCamera = false;
  bool _isRecordTransitioning = false;

  int _recordingDurationMs = 0;
  StreamSubscription<int>? _durationSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _singleCameraService = SingleCameraService();
    _dualCameraService = DualCameraService();

    _singleCameraService.addListener(_onCameraServiceUpdated);
    _dualCameraService.addListener(_onCameraServiceUpdated);

    _setup();
  }

  void _onCameraServiceUpdated() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _setup() async {
    try {
      // 1. Check existing permissions safely with timeout
      final permStatus = await _permissionService
          .checkPermissions()
          .timeout(const Duration(seconds: 4), onTimeout: () {
        return const PermissionStatusResult(
          hasCamera: false,
          hasMicrophone: false,
          hasStorage: true,
        );
      });

      if (!permStatus.isRecordingReady) {
        final req = await _permissionService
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
      final settings = _settingsService.settings;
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

      // Fallback if user pref was dual but hardware unsupported
      if (_mode == RecordingMode.dual && !(_capability?.isDualCameraSupported ?? false)) {
        _mode = RecordingMode.single;
      }
    } catch (e) {
      debugPrint('Error in CameraScreen._setup: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingPermissions = false;
        });
      }
    }

    if (_isPermissionsGranted && mounted) {
      await _initializeActiveCamera();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isPermissionsGranted) return;

    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _disposeCurrentCamera();
    } else if (state == AppLifecycleState.resumed) {
      _initializeActiveCamera();
    }
  }

  Future<void> _initializeActiveCamera() async {
    if (_isInitializingCamera) return;
    setState(() => _isInitializingCamera = true);
    _durationSubscription?.cancel();

    try {
      if (_mode == RecordingMode.single) {
        await _singleCameraService.initialize(
          quality: _quality,
          enableAudio: _audioEnabled,
        );
        _durationSubscription =
            _singleCameraService.recordingDurationStream.listen((ms) {
          if (mounted) setState(() => _recordingDurationMs = ms);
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
            if (mounted) setState(() => _recordingDurationMs = ms);
          });
        }
      }
    } catch (e) {
      debugPrint('Error initializing active camera: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isInitializingCamera = false;
        });
      }
    }
  }

  Future<void> _disposeCurrentCamera() async {
    _durationSubscription?.cancel();
    if (_mode == RecordingMode.single) {
      await _singleCameraService.releaseHardware();
    } else {
      await _dualCameraService.releaseHardware();
    }
  }

  Future<void> _switchMode(RecordingMode newMode) async {
    if (_mode == newMode || _isRecording) return;

    await _disposeCurrentCamera();
    setState(() {
      _mode = newMode;
    });
    await _initializeActiveCamera();
  }

  bool get _isRecording {
    return _mode == RecordingMode.single
        ? _singleCameraService.isRecording
        : _dualCameraService.isRecording;
  }

  Future<void> _toggleRecording() async {
    if (_isRecordTransitioning) return;
    _isRecordTransitioning = true;

    try {
      if (_isRecording) {
        // Stop recording
        final path = _mode == RecordingMode.single
            ? await _singleCameraService.stopRecording()
            : await _dualCameraService.stopRecording();

        if (path != null && mounted) {
          // Save to persistent library
          final item = await _libraryService.addRecording(
            filePath: path,
            mode: _mode,
            layout: _mode == RecordingMode.dual ? _dualLayout : null,
            durationMs: _recordingDurationMs,
            width: _quality.width,
            height: _quality.height,
          );

          // Release live camera hardware while reviewing so playback doesn't lag
          await _disposeCurrentCamera();

          // Immediately open review screen
          if (mounted) {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => VideoReviewScreen(
                  item: item,
                  libraryService: _libraryService,
                ),
              ),
            );
            if (mounted) {
              await _initializeActiveCamera();
            }
          }
        }
      } else {
        // Start recording
        setState(() => _recordingDurationMs = 0);
        try {
          if (_mode == RecordingMode.single) {
            await _singleCameraService.startRecording();
          } else {
            if (_capability == null || !_capability!.isDualCameraSupported) {
              _showCapabilityDialog();
              return;
            }
            await _dualCameraService.startRecording();
          }
          if (mounted) setState(() {});
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Failed to start recording: $e')),
            );
          }
        }
      }
    } finally {
      _isRecordTransitioning = false;
    }
  }

  void _showCapabilityDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Dual-Camera Unavailable'),
        content: Text(
          _capability?.reason ??
              'Concurrent camera streaming is not supported on this device hardware.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Dismiss'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _switchMode(RecordingMode.single);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentCyan,
              foregroundColor: Colors.black,
            ),
            child: const Text('Use Single Camera'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _singleCameraService.removeListener(_onCameraServiceUpdated);
    _dualCameraService.removeListener(_onCameraServiceUpdated);
    _durationSubscription?.cancel();
    _singleCameraService.dispose();
    _dualCameraService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingPermissions) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.recordingRed),
        ),
      );
    }

    if (!_isPermissionsGranted) {
      return _buildPermissionRequestScreen();
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Camera Preview Layer
          _buildCameraPreviewLayer(),

          // 2. Capability Warning Banner (if Dual mode selected on unsupported hardware)
          if (_mode == RecordingMode.dual &&
              _capability != null &&
              !_capability!.isDualCameraSupported)
            Positioned(
              top: 100,
              left: 0,
              right: 0,
              child: CapabilityNoticeBanner(
                capability: _capability!,
                onFallbackToSingle: () => _switchMode(RecordingMode.single),
                onViewDiagnostics: _showCapabilityDialog,
              ),
            ),

          // 3. Recording Timer Badge (top center, below top bar)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 58),
                child: Center(
                  child: RecordingTimerBadge(
                    durationMs: _recordingDurationMs,
                    isRecording: _isRecording,
                  ),
                ),
              ),
            ),
          ),

          // 4. Top Controls Bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: CameraTopBar(
              mode: _mode,
              quality: _quality,
              audioEnabled: _audioEnabled,
              dualLayout: _dualLayout,
              isRecording: _isRecording,
              isDualSupported: _capability?.isDualCameraSupported ?? false,
              onToggleAudio: () {
                setState(() => _audioEnabled = !_audioEnabled);
                _initializeActiveCamera();
              },
              onQualityChanged: (q) {
                setState(() => _quality = q);
                _initializeActiveCamera();
              },
              onLayoutChanged: (layout) {
                setState(() => _dualLayout = layout);
                _dualCameraService.setLayout(layout);
              },
              onSwitchCamera: _mode == RecordingMode.single
                  ? () => _singleCameraService.switchCamera()
                  : null,
            ),
          ),

          // 5. Bottom Controls Bar
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: CameraBottomBar(
              mode: _mode,
              onModeChanged: _switchMode,
              isRecording: _isRecording,
              isDualSupported: _capability?.isDualCameraSupported ?? false,
              onRecordTap: _toggleRecording,
              onOpenLibrary: () async {
                final navigator = Navigator.of(context);
                await _disposeCurrentCamera();
                if (!mounted) return;
                await navigator.push(
                  MaterialPageRoute(
                    builder: (_) => VideoLibraryScreen(
                      libraryService: _libraryService,
                    ),
                  ),
                );
                if (mounted) {
                  await _initializeActiveCamera();
                }
              },
              onOpenSettings: () async {
                final navigator = Navigator.of(context);
                await _disposeCurrentCamera();
                if (!mounted) return;
                await navigator.push(
                  MaterialPageRoute(
                    builder: (_) => SettingsScreen(
                      settingsService: _settingsService,
                      libraryService: _libraryService,
                      capability: _capability,
                      onSettingsChanged: (updated) {
                        setState(() {
                          _quality = updated.defaultQuality;
                          _audioEnabled = updated.audioEnabled;
                          _dualLayout = updated.defaultDualLayout;
                        });
                      },
                    ),
                  ),
                );
                if (mounted) {
                  await _initializeActiveCamera();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraPreviewLayer() {
    if (_mode == RecordingMode.single) {
      if (_singleCameraService.isSimulated) {
        return _buildSimulatedCameraPreview();
      }

      if (_singleCameraService.state == CameraServiceState.error) {
        return _buildCameraErrorView(
          _singleCameraService.errorMessage ?? 'Camera initialization failed on this device.',
        );
      }

      final controller = _singleCameraService.controller;
      if (controller == null || !controller.value.isInitialized) {
        return _buildLoadingPreview('Initializing camera...');
      }

      final previewSize = controller.value.previewSize;
      if (previewSize == null) {
        return Center(child: CameraPreview(controller));
      }
      final isPortrait =
          MediaQuery.of(context).orientation == Orientation.portrait;
      return SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: isPortrait ? previewSize.height : previewSize.width,
            height: isPortrait ? previewSize.width : previewSize.height,
            child: CameraPreview(controller),
          ),
        ),
      );
    } else {
      // Dual Camera Mode
      if (_capability == null || !_capability!.isDualCameraSupported) {
        return _buildUnsupportedDualPreview();
      }

      if (_dualLayout == DualCameraLayout.pip) {
        return PipDualPreview(
          primaryTextureId: _dualCameraService.primaryTextureId,
          secondaryTextureId: _dualCameraService.secondaryTextureId,
          primaryCamera: _dualCameraService.primaryCamera,
          onSwap: () => _dualCameraService.swapCameras(),
          isRecording: _isRecording,
        );
      } else {
        return SplitDualPreview(
          primaryTextureId: _dualCameraService.primaryTextureId,
          secondaryTextureId: _dualCameraService.secondaryTextureId,
          primaryCamera: _dualCameraService.primaryCamera,
          onSwap: () => _dualCameraService.swapCameras(),
          isRecording: _isRecording,
        );
      }
    }
  }

  Widget _buildCameraErrorView(String message) {
    return Container(
      color: AppColors.background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.surfaceElevated,
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: const Icon(
                  Icons.videocam_off_rounded,
                  size: 48,
                  color: AppColors.accentAmber,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Camera Hardware Unavailable',
                style: AppTypography.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                message,
                style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    _singleCameraService.enableSimulationMode();
                  },
                  icon: const Icon(Icons.smart_display_outlined),
                  label: const Text('Enable Emulator Demo Mode'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentCyan,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    _initializeActiveCamera();
                  },
                  icon: const Icon(Icons.refresh_rounded, color: AppColors.textPrimary),
                  label: const Text(
                    'Retry Camera Detection',
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.cardBorder),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSimulatedCameraPreview() {
    final isFront = _singleCameraService.isFrontCamera;
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.center,
          radius: 0.9,
          colors: [
            Color(0xFF1E2430),
            Color(0xFF0F1218),
            Color(0xFF07080B),
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _ViewfinderGridPainter(),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _isRecording
                          ? AppColors.recordingRed
                          : AppColors.accentCyan.withValues(alpha: 0.7),
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      isFront ? Icons.face_rounded : Icons.camera_alt_outlined,
                      size: 46,
                      color: _isRecording ? AppColors.recordingRed : AppColors.accentCyan,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _isRecording ? AppColors.recordingRed : AppColors.cardBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isRecording ? AppColors.recordingRed : AppColors.accentGreen,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'EMULATOR DEMO • ${isFront ? "FRONT LENS" : "REAR LENS"} • ${_quality.shortName.toUpperCase()}',
                        style: AppTypography.badge.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingPreview(String message) {
    return Container(
      color: AppColors.background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: AppColors.recordingRed),
              const SizedBox(height: 16),
              Text(
                message,
                style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              TextButton.icon(
                onPressed: () {
                  _singleCameraService.enableSimulationMode();
                },
                icon: const Icon(Icons.smart_display_outlined, color: AppColors.accentCyan),
                label: const Text(
                  'Switch to Emulator Demo Mode',
                  style: TextStyle(color: AppColors.accentCyan),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnsupportedDualPreview() {
    return Container(
      color: AppColors.background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_outlined,
                size: 64,
                color: AppColors.textMuted,
              ),
              const SizedBox(height: 16),
              Text(
                'Dual Camera Unavailable',
                style: AppTypography.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _capability?.reason ??
                    'This device hardware does not support concurrent front and rear camera capture.',
                style: AppTypography.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => _switchMode(RecordingMode.single),
                icon: const Icon(Icons.videocam),
                label: const Text('Switch to Single Camera'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentCyan,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPermissionRequestScreen() {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.surfaceElevated,
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    size: 56,
                    color: AppColors.recordingRed,
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'Camera & Microphone Access',
                  style: AppTypography.displayLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Vidicam requires camera and microphone permissions to capture high-definition single and dual-camera video recordings.',
                  style: AppTypography.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 36),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () async {
                      final req = await _permissionService
                          .requestRecordingPermissions();
                      if (req.isRecordingReady) {
                        setState(() => _isPermissionsGranted = true);
                        _initializeActiveCamera();
                      } else {
                        await _permissionService.openSettings();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.recordingRed,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Enable Camera Access',
                      style: AppTypography.titleMedium,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ViewfinderGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 1;

    // Rule of thirds lines
    final wThird = size.width / 3;
    final hThird = size.height / 3;

    canvas.drawLine(Offset(wThird, 0), Offset(wThird, size.height), gridPaint);
    canvas.drawLine(Offset(wThird * 2, 0), Offset(wThird * 2, size.height), gridPaint);
    canvas.drawLine(Offset(0, hThird), Offset(size.width, hThird), gridPaint);
    canvas.drawLine(Offset(0, hThird * 2), Offset(size.width, hThird * 2), gridPaint);

    // Viewfinder corner brackets
    final bracketPaint = Paint()
      ..color = AppColors.accentCyan.withValues(alpha: 0.7)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    const cornerSize = 24.0;
    const margin = 20.0;

    // Top-left
    canvas.drawLine(const Offset(margin, margin + cornerSize), const Offset(margin, margin), bracketPaint);
    canvas.drawLine(const Offset(margin, margin), const Offset(margin + cornerSize, margin), bracketPaint);

    // Top-right
    canvas.drawLine(Offset(size.width - margin - cornerSize, margin), Offset(size.width - margin, margin), bracketPaint);
    canvas.drawLine(Offset(size.width - margin, margin), Offset(size.width - margin, margin + cornerSize), bracketPaint);

    // Bottom-left
    canvas.drawLine(Offset(margin, size.height - margin - cornerSize), Offset(margin, size.height - margin), bracketPaint);
    canvas.drawLine(Offset(margin, size.height - margin), Offset(margin + cornerSize, size.height - margin), bracketPaint);

    // Bottom-right
    canvas.drawLine(Offset(size.width - margin - cornerSize, size.height - margin), Offset(size.width - margin, size.height - margin), bracketPaint);
    canvas.drawLine(Offset(size.width - margin, size.height - margin), Offset(size.width - margin, size.height - margin - cornerSize), bracketPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

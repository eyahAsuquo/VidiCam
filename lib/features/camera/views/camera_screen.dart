import 'package:camera/camera.dart' hide CameraController;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vidicam/core/constants/app_dimensions.dart';
import 'package:vidicam/core/constants/app_strings.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/features/camera/controllers/camera_controller.dart';
import 'package:vidicam/features/camera/domain/camera_service_interface.dart';
import 'package:vidicam/features/camera/models/camera_quality.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import 'package:vidicam/features/library/controllers/library_controller.dart';
import 'package:vidicam/features/library/views/video_library_screen.dart';
import 'package:vidicam/features/review/views/video_review_screen.dart';
import 'package:vidicam/features/settings/controllers/settings_controller.dart';
import 'package:vidicam/features/settings/views/settings_screen.dart';
import 'widgets/camera_controls.dart';
import 'widgets/pip_dual_preview.dart';
import 'widgets/recording_timer_badge.dart';
import 'widgets/split_dual_preview.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CameraController>().setup(context.read<SettingsController>());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    final camera = context.read<CameraController>();
    if (!camera.isPermissionsGranted) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      camera.releaseCurrentCamera();
    } else if (state == AppLifecycleState.resumed) {
      camera.initializeActiveCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _onRecordTap(BuildContext context, CameraController camera) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final library = context.read<LibraryController>();

    try {
      final item = await camera.toggleRecording(library);
      if (item != null && mounted) {
        await camera.releaseCurrentCamera();
        if (!mounted) return;
        await navigator.push(
          MaterialPageRoute(builder: (_) => VideoReviewScreen(item: item)),
        );
        if (mounted) {
          await camera.initializeActiveCamera();
        }
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Failed to start recording: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<CameraController>(
      builder: (context, camera, _) {
        if (camera.isCheckingPermissions) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: CircularProgressIndicator(color: AppColors.recordingRed),
            ),
          );
        }

        if (!camera.isPermissionsGranted) {
          return _buildPermissionRequestScreen(camera);
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          body: Stack(
            fit: StackFit.expand,
            children: [
              _buildCameraPreviewLayer(context, camera),
              if (camera.isUniversalDualMode)
                Positioned(
                  top: 108,
                  left: 16,
                  right: 16,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.accentCyan.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.layers_outlined,
                              size: 16, color: AppColors.accentCyan),
                          const SizedBox(width: 8),
                          Text(
                            camera.universalDualStep ==
                                    UniversalDualStep.step1Main
                                ? '${AppStrings.dualStep1Label} (${camera.dualLayout.shortName})'
                                : camera.universalDualStep ==
                                        UniversalDualStep.step2Reaction
                                    ? AppStrings.dualStep2Label
                                    : AppStrings.dualComposingLabel,
                            style: AppTypography.badge.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (camera.universalDualStep ==
                                  UniversalDualStep.step2Reaction &&
                              !camera.isRecording) ...[
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: camera.cancelUniversalDualStep1,
                              child: const Text(
                                'Reset',
                                style: TextStyle(
                                  color: AppColors.accentAmber,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(
                        top: AppDimensions.timerBadgeTopPadding),
                    child: Center(
                      child: Selector<CameraController,
                          ({int durationMs, bool isRecording})>(
                        selector: (_, c) => (
                          durationMs: c.recordingDurationMs,
                          isRecording: c.isRecording,
                        ),
                        builder: (_, state, _) => RecordingTimerBadge(
                          durationMs: state.durationMs,
                          isRecording: state.isRecording,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: CameraTopBar(
                  mode: camera.mode,
                  quality: camera.quality,
                  audioEnabled: camera.audioEnabled,
                  dualLayout: camera.dualLayout,
                  isRecording: camera.isRecording,
                  isDualSupported: camera.isDualSupported,
                  onToggleAudio: camera.toggleAudio,
                  onQualityChanged: camera.setQuality,
                  onLayoutChanged: camera.setDualLayout,
                  onSwitchCamera:
                      (camera.mode == RecordingMode.single ||
                              camera.isUniversalDualMode)
                          ? camera.switchSingleCamera
                          : null,
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: CameraBottomBar(
                  mode: camera.mode,
                  onModeChanged: camera.switchMode,
                  isRecording: camera.isRecording,
                  isDualSupported: camera.isDualSupported,
                  onRecordTap: () => _onRecordTap(context, camera),
                  onOpenLibrary: () async {
                    final navigator = Navigator.of(context);
                    await camera.releaseCurrentCamera();
                    if (!mounted) return;
                    await navigator.push(
                      MaterialPageRoute(
                        builder: (_) => const VideoLibraryScreen(),
                      ),
                    );
                    if (mounted) {
                      await camera.initializeActiveCamera();
                    }
                  },
                  onOpenSettings: () async {
                    final navigator = Navigator.of(context);
                    await camera.releaseCurrentCamera();
                    if (!mounted) return;
                    await navigator.push(
                      MaterialPageRoute(
                        builder: (_) => SettingsScreen(
                          capability: camera.capability,
                          onSettingsChanged: camera.applySettings,
                        ),
                      ),
                    );
                    if (mounted) {
                      await camera.initializeActiveCamera();
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCameraPreviewLayer(
    BuildContext context,
    CameraController camera,
  ) {
    final single = camera.singleCameraService;
    final dual = camera.dualCameraService;

    if (camera.mode == RecordingMode.single || camera.isUniversalDualMode) {
      if (single.isSimulated) {
        return _buildSimulatedCameraPreview(camera);
      }

      if (single.state == CameraServiceState.error) {
        return _buildCameraErrorView(
          camera,
          single.errorMessage ?? 'Camera initialization failed on this device.',
        );
      }

      final controller = single.controller;
      if (controller == null || !controller.value.isInitialized) {
        return _buildLoadingPreview(camera, AppStrings.cameraInitializing);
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
      if (!camera.isDualSupported) {
        return _buildUnsupportedDualPreview(camera);
      }

      if (camera.dualLayout == DualCameraLayout.pip) {
        return PipDualPreview(
          primaryTextureId: dual.primaryTextureId,
          secondaryTextureId: dual.secondaryTextureId,
          primaryCamera: dual.primaryCamera,
          onSwap: camera.swapDualCameras,
          isRecording: camera.isRecording,
        );
      } else {
        return SplitDualPreview(
          primaryTextureId: dual.primaryTextureId,
          secondaryTextureId: dual.secondaryTextureId,
          primaryCamera: dual.primaryCamera,
          onSwap: camera.swapDualCameras,
          isRecording: camera.isRecording,
        );
      }
    }
  }

  Widget _buildCameraErrorView(CameraController camera, String message) {
    return Container(
      color: AppColors.background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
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
                AppStrings.cameraHardwareUnavailable,
                style: AppTypography.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                message,
                style: AppTypography.bodyMedium
                    .copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: camera.enableSimulationMode,
                  icon: const Icon(Icons.smart_display_outlined),
                  label: const Text(AppStrings.enableEmulatorDemoMode),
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
                  onPressed: camera.initializeActiveCamera,
                  icon: const Icon(Icons.refresh_rounded,
                      color: AppColors.textPrimary),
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

  Widget _buildSimulatedCameraPreview(CameraController camera) {
    final isFront = camera.singleCameraService.isFrontCamera;
    final isRecording = camera.isRecording;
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
          CustomPaint(painter: _ViewfinderGridPainter()),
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
                      color: isRecording
                          ? AppColors.recordingRed
                          : AppColors.accentCyan.withValues(alpha: 0.7),
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      isFront ? Icons.face_rounded : Icons.camera_alt_outlined,
                      size: 46,
                      color: isRecording
                          ? AppColors.recordingRed
                          : AppColors.accentCyan,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isRecording
                          ? AppColors.recordingRed
                          : AppColors.cardBorder,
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
                          color: isRecording
                              ? AppColors.recordingRed
                              : AppColors.accentGreen,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'EMULATOR DEMO • ${isFront ? "FRONT LENS" : "REAR LENS"} • ${camera.quality.shortName.toUpperCase()}',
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

  Widget _buildLoadingPreview(CameraController camera, String message) {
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
                style: AppTypography.bodyMedium
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              TextButton.icon(
                onPressed: camera.enableSimulationMode,
                icon: const Icon(Icons.smart_display_outlined,
                    color: AppColors.accentCyan),
                label: const Text(
                  AppStrings.switchToEmulatorDemoMode,
                  style: TextStyle(color: AppColors.accentCyan),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnsupportedDualPreview(CameraController camera) {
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
              const Text(
                'Dual Camera Unavailable',
                style: AppTypography.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                camera.capability?.reason ??
                    'This device hardware does not support concurrent front and rear camera capture.',
                style: AppTypography.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => camera.switchMode(RecordingMode.single),
                icon: const Icon(Icons.videocam),
                label: const Text('Switch to Single Camera'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentCyan,
                  foregroundColor: Colors.black,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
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

  Widget _buildPermissionRequestScreen(CameraController camera) {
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
                    onPressed: camera.requestPermissionsAndStart,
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

    final wThird = size.width / 3;
    final hThird = size.height / 3;

    canvas.drawLine(Offset(wThird, 0), Offset(wThird, size.height), gridPaint);
    canvas.drawLine(
        Offset(wThird * 2, 0), Offset(wThird * 2, size.height), gridPaint);
    canvas.drawLine(Offset(0, hThird), Offset(size.width, hThird), gridPaint);
    canvas.drawLine(
        Offset(0, hThird * 2), Offset(size.width, hThird * 2), gridPaint);

    final bracketPaint = Paint()
      ..color = AppColors.accentCyan.withValues(alpha: 0.7)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    const cornerSize = 24.0;
    const margin = 20.0;

    canvas.drawLine(const Offset(margin, margin + cornerSize),
        const Offset(margin, margin), bracketPaint);
    canvas.drawLine(const Offset(margin, margin),
        const Offset(margin + cornerSize, margin), bracketPaint);

    canvas.drawLine(Offset(size.width - margin - cornerSize, margin),
        Offset(size.width - margin, margin), bracketPaint);
    canvas.drawLine(Offset(size.width - margin, margin),
        Offset(size.width - margin, margin + cornerSize), bracketPaint);

    canvas.drawLine(Offset(margin, size.height - margin - cornerSize),
        Offset(margin, size.height - margin), bracketPaint);
    canvas.drawLine(Offset(margin, size.height - margin),
        Offset(margin + cornerSize, size.height - margin), bracketPaint);

    canvas.drawLine(
        Offset(size.width - margin - cornerSize, size.height - margin),
        Offset(size.width - margin, size.height - margin),
        bracketPaint);
    canvas.drawLine(
        Offset(size.width - margin, size.height - margin - cornerSize),
        Offset(size.width - margin, size.height - margin),
        bracketPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

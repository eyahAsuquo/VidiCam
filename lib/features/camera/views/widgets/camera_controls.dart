import 'package:flutter/material.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/features/camera/models/camera_quality.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';
import 'package:vidicam/features/camera/models/recording_mode.dart';
import 'package:vidicam/shared/widgets/premium_icon_button.dart';
import 'package:vidicam/shared/widgets/record_button.dart';
import 'package:vidicam/shared/widgets/status_pill.dart';
import 'camera_mode_switch.dart';

class CameraTopBar extends StatelessWidget {
  final RecordingMode mode;
  final CameraQuality quality;
  final bool audioEnabled;
  final DualCameraLayout dualLayout;
  final bool isRecording;
  final bool isDualSupported;
  final VoidCallback onToggleAudio;
  final ValueChanged<CameraQuality> onQualityChanged;
  final ValueChanged<DualCameraLayout> onLayoutChanged;
  final VoidCallback? onSwitchCamera;

  const CameraTopBar({
    super.key,
    required this.mode,
    required this.quality,
    required this.audioEnabled,
    required this.dualLayout,
    required this.isRecording,
    required this.isDualSupported,
    required this.onToggleAudio,
    required this.onQualityChanged,
    required this.onLayoutChanged,
    this.onSwitchCamera,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Audio toggle button
            PremiumIconButton(
              icon: audioEnabled ? Icons.mic : Icons.mic_off,
              onTap: isRecording ? null : onToggleAudio,
              tooltip: audioEnabled ? 'Audio Enabled' : 'Audio Muted',
              isSelected: audioEnabled,
              size: 42,
              iconSize: 20,
            ),

            // Center: Quality pill or Dual layout selector
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Quality selector pill
                PopupMenuButton<CameraQuality>(
                  enabled: !isRecording,
                  initialValue: quality,
                  onSelected: onQualityChanged,
                  color: AppColors.surfaceElevated,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppColors.cardBorder),
                  ),
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: CameraQuality.p720,
                      child: Text('720p HD (Default 30 fps)'),
                    ),
                    const PopupMenuItem(
                      value: CameraQuality.p1080,
                      child: Text('1080p Full HD'),
                    ),
                    const PopupMenuItem(
                      value: CameraQuality.p480,
                      child: Text('480p SD'),
                    ),
                  ],
                  child: StatusPill(
                    label: quality.shortName,
                    icon: Icons.hd_outlined,
                  ),
                ),

                if (mode == RecordingMode.dual) ...[
                  const SizedBox(width: 8),
                  // Layout selector (PiP vs Split)
                  StatusPill(
                    label: dualLayout.shortName,
                    icon: dualLayout == DualCameraLayout.pip
                        ? Icons.picture_in_picture_alt
                        : Icons.vertical_split,
                    onTap: isRecording
                        ? null
                        : () {
                            onLayoutChanged(
                              dualLayout == DualCameraLayout.pip
                                  ? DualCameraLayout.split
                                  : DualCameraLayout.pip,
                            );
                          },
                  ),
                ],
              ],
            ),

            // Right: Camera switch button in Single mode, or capability indicator in Dual
            if (mode == RecordingMode.single)
              PremiumIconButton(
                icon: Icons.flip_camera_ios,
                onTap: isRecording ? null : onSwitchCamera,
                tooltip: 'Switch Camera',
                size: 42,
                iconSize: 20,
              )
            else
              PremiumIconButton(
                icon: isDualSupported ? Icons.check_circle_outline : Icons.info_outline,
                iconColor: isDualSupported ? AppColors.accentGreen : AppColors.accentAmber,
                size: 42,
                iconSize: 20,
              ),
          ],
        ),
      ),
    );
  }
}

class CameraBottomBar extends StatelessWidget {
  final RecordingMode mode;
  final ValueChanged<RecordingMode> onModeChanged;
  final bool isRecording;
  final bool isDualSupported;
  final VoidCallback onRecordTap;
  final VoidCallback onOpenLibrary;
  final VoidCallback onOpenSettings;

  const CameraBottomBar({
    super.key,
    required this.mode,
    required this.onModeChanged,
    required this.isRecording,
    required this.isDualSupported,
    required this.onRecordTap,
    required this.onOpenLibrary,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Mode Selector
            CameraModeSwitch(
              selectedMode: mode,
              onModeChanged: onModeChanged,
              isRecording: isRecording,
              isDualSupported: isDualSupported,
            ),
            const SizedBox(height: 24),

            // Action row: Library, Record Button, Settings
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Library Access Button
                PremiumIconButton(
                  icon: Icons.photo_library_outlined,
                  onTap: isRecording ? null : onOpenLibrary,
                  tooltip: 'Video Library',
                  size: 52,
                  iconSize: 24,
                ),

                // Primary Record / Stop Button
                RecordButton(
                  isRecording: isRecording,
                  onTap: onRecordTap,
                  size: 80,
                ),

                // Settings Access Button
                PremiumIconButton(
                  icon: Icons.tune,
                  onTap: isRecording ? null : onOpenSettings,
                  tooltip: 'Settings',
                  size: 52,
                  iconSize: 24,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

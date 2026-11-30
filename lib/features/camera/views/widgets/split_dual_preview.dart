import 'package:flutter/material.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';

class SplitDualPreview extends StatelessWidget {
  final int? primaryTextureId;
  final int? secondaryTextureId;
  final PrimaryCameraSource primaryCamera;
  final VoidCallback onSwap;
  final bool isRecording;

  const SplitDualPreview({
    super.key,
    required this.primaryTextureId,
    required this.secondaryTextureId,
    required this.primaryCamera,
    required this.onSwap,
    required this.isRecording,
  });

  @override
  Widget build(BuildContext context) {
    final topCameraLabel = primaryCamera == PrimaryCameraSource.back ? 'REAR' : 'FRONT';
    final bottomCameraLabel = primaryCamera == PrimaryCameraSource.back ? 'FRONT' : 'REAR';

    return Stack(
      children: [
        Column(
          children: [
            // Top Camera Stream
            Expanded(
              child: Container(
                width: double.infinity,
                color: Colors.black,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (primaryTextureId != null)
                      FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: 720,
                          height: 720,
                          child: Texture(textureId: primaryTextureId!),
                        ),
                      )
                    else
                      _buildPlaceholder(topCameraLabel),
                    Positioned(
                      top: 50,
                      left: 16,
                      child: _buildBadge(topCameraLabel),
                    ),
                  ],
                ),
              ),
            ),

            // Divider Bar
            Container(
              height: 3,
              color: isRecording ? AppColors.recordingRed : AppColors.pipBorder,
            ),

            // Bottom Camera Stream
            Expanded(
              child: Container(
                width: double.infinity,
                color: Colors.black,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (secondaryTextureId != null)
                      FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: 720,
                          height: 720,
                          child: Texture(textureId: secondaryTextureId!),
                        ),
                      )
                    else
                      _buildPlaceholder(bottomCameraLabel),
                    Positioned(
                      top: 16,
                      left: 16,
                      child: _buildBadge(bottomCameraLabel),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        // Floating Swap Button positioned on divider
        Center(
          child: GestureDetector(
            onTap: onSwap,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surfaceElevated,
                border: Border.all(
                  color: isRecording ? AppColors.recordingRed : AppColors.cardBorder,
                  width: 1.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black54,
                    blurRadius: 10,
                  ),
                ],
              ),
              child: const Icon(
                Icons.swap_vert,
                size: 20,
                color: AppColors.iconLight,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.overlayDark,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Text(
        label,
        style: AppTypography.badge.copyWith(
          color: AppColors.accentCyan,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildPlaceholder(String label) {
    return Container(
      color: AppColors.surfaceElevated,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.videocam_outlined,
              size: 40,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 6),
            Text(
              '$label CAMERA',
              style: AppTypography.badge.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/features/camera/models/dual_camera_layout.dart';

class PipDualPreview extends StatefulWidget {
  final int? primaryTextureId;
  final int? secondaryTextureId;
  final PrimaryCameraSource primaryCamera;
  final VoidCallback onSwap;
  final bool isRecording;

  const PipDualPreview({
    super.key,
    required this.primaryTextureId,
    required this.secondaryTextureId,
    required this.primaryCamera,
    required this.onSwap,
    required this.isRecording,
  });

  @override
  State<PipDualPreview> createState() => _PipDualPreviewState();
}

class _PipDualPreviewState extends State<PipDualPreview> {
  // Offset for draggable PiP window
  Offset _pipPosition = const Offset(20, 100);

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Primary Camera Preview (Full Screen)
        if (widget.primaryTextureId != null)
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: 720,
              height: 1280,
              child: Texture(textureId: widget.primaryTextureId!),
            ),
          )
        else
          _buildPlaceholder(
            title: widget.primaryCamera == PrimaryCameraSource.back
                ? 'Rear Camera Stream'
                : 'Front Camera Stream',
          ),

        // Primary Camera Label Tag
        Positioned(
          top: 50,
          left: 20,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceGlass,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Text(
              widget.primaryCamera == PrimaryCameraSource.back
                  ? 'MAIN: REAR'
                  : 'MAIN: FRONT',
              style: AppTypography.badge.copyWith(
                color: AppColors.accentCyan,
                fontSize: 9,
              ),
            ),
          ),
        ),

        // Draggable Secondary Camera PiP Window
        Positioned(
          right: _pipPosition.dx,
          top: _pipPosition.dy,
          child: GestureDetector(
            onPanUpdate: (details) {
              setState(() {
                _pipPosition = Offset(
                  (_pipPosition.dx - details.delta.dx).clamp(16.0, 240.0),
                  (_pipPosition.dy + details.delta.dy).clamp(80.0, 500.0),
                );
              });
            },
            child: Container(
              width: 120,
              height: 180,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: widget.isRecording
                      ? AppColors.recordingRed
                      : AppColors.pipBorder,
                  width: 2.0,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black45,
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (widget.secondaryTextureId != null)
                      FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: 720,
                          height: 1280,
                          child: Texture(textureId: widget.secondaryTextureId!),
                        ),
                      )
                    else
                      _buildPlaceholder(
                        title: widget.primaryCamera == PrimaryCameraSource.back
                            ? 'Front'
                            : 'Rear',
                        isCompact: true,
                      ),

                    // Inset Label
                    Positioned(
                      bottom: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.overlayDark,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          widget.primaryCamera == PrimaryCameraSource.back
                              ? 'FRONT'
                              : 'REAR',
                          style: AppTypography.badge.copyWith(
                            fontSize: 8,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),

                    // Swap Button overlay on PiP
                    Positioned(
                      top: 4,
                      right: 4,
                      child: GestureDetector(
                        onTap: widget.onSwap,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.surfaceGlass,
                          ),
                          child: const Icon(
                            Icons.swap_horiz,
                            size: 14,
                            color: AppColors.iconLight,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlaceholder({required String title, bool isCompact = false}) {
    return Container(
      color: AppColors.surfaceElevated,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.camera_alt_outlined,
              size: isCompact ? 24 : 48,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: isCompact
                  ? AppTypography.badge.copyWith(color: AppColors.textMuted)
                  : AppTypography.bodyMedium.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
